// Prints main.dart with calls to worlds_line_trace.dart put in, so that as it
// runs it sends each line that starts and each variable that a line sets. The
// Dart VM has no hook that is called on each line, so this parses the file
// with the analyzer to find where each statement starts and ends, and puts a
// call in front of each statement, and one after each statement that sets a
// variable. Nothing it puts in has a new line, so every line keeps its number.
//
// Usage: dart trace_lines.dart main.dart [columns] > traced/main.dart
//
// The calls put in move the code after them along its line, so a column in the
// traced copy is further right than in main.dart. If a second path is given,
// this writes one line to it for each call put in: the line, the column in
// main.dart where the call goes, and the call's length, separated by tabs, in
// the order they appear. bin/runtime-error.awk uses it to give an error's
// column in main.dart.
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

void main(List<String> args) {
  final source = File(args[0]).readAsStringSync();
  final result = parseString(content: source, throwIfDiagnostics: false);
  if (result.errors.isNotEmpty) {
    exit(1);
  }
  final tracer = _Tracer(result.lineInfo);
  result.unit.accept(tracer);

  final directive = result.unit.directives.whereType<LibraryDirective>().firstOrNull;
  tracer.insert(directive?.end ?? 0, -1, "import 'worlds_line_trace.dart' as worlds_trace;");

  final insertions = tracer.insertions
    ..sort((a, b) => a.offset != b.offset ? b.offset.compareTo(a.offset) : b.order.compareTo(a.order));
  final traced = StringBuffer();
  var text = source;
  for (final insertion in insertions) {
    text = text.substring(0, insertion.offset) + insertion.text + text.substring(insertion.offset);
  }
  traced.write(text);
  stdout.write(traced);

  if (args.length > 1) {
    final columns = StringBuffer();
    for (final insertion in insertions.reversed) {
      final location = result.lineInfo.getLocation(insertion.offset);
      columns.writeln('${location.lineNumber}\t${location.columnNumber}\t${insertion.text.length}');
    }
    File(args[1]).writeAsStringSync(columns.toString());
  }
}

class _Insertion {
  _Insertion(this.offset, this.order, this.text);
  final int offset;
  final int order;
  final String text;
}

String _quoted(String name) => "'${name.replaceAll(r'$', r'\$')}'";

class _Tracer extends RecursiveAstVisitor<void> {
  _Tracer(this.lineInfo);

  final LineInfo lineInfo;
  final insertions = <_Insertion>[];

  void insert(int offset, int order, String text) => insertions.add(_Insertion(offset, order, text));

  int lineOf(int offset) => lineInfo.getLocation(offset).lineNumber;

  // A function, method or loop body starts with its line each time it runs,
  // with the values of its parameters.
  final _entries = <Block, (int, List<String>)>{};

  void _enter(FunctionBody body, int line, FormalParameterList? parameters) {
    if (body is BlockFunctionBody) {
      final names = [for (final p in parameters?.parameters ?? <FormalParameter>[]) if (p.name != null) p.name!.lexeme];
      _entries[body.block] = (line, names);
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    _enter(node.functionExpression.body, lineOf(node.offset), node.functionExpression.parameters);
    super.visitFunctionDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _enter(node.body, lineOf(node.offset), node.parameters);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) {
    _enter(node.body, lineOf(node.offset), node.parameters);
    super.visitConstructorDeclaration(node);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    if (node.parent is! FunctionDeclaration) _enter(node.body, lineOf(node.offset), node.parameters);
    super.visitFunctionExpression(node);
  }

  void _loop(AstNode loop, Statement body, List<String> variables) {
    if (body is Block) _entries[body] = (lineOf(loop.offset), variables);
  }

  @override
  void visitForStatement(ForStatement node) {
    final parts = node.forLoopParts;
    final variables = switch (parts) {
      ForPartsWithDeclarations() => [for (final v in parts.variables.variables) v.name.lexeme],
      ForEachPartsWithDeclaration() => [parts.loopVariable.name.lexeme],
      ForEachPartsWithIdentifier() => [parts.identifier.name],
      _ => <String>[],
    };
    _loop(node, node.body, variables);
    super.visitForStatement(node);
  }

  @override
  void visitWhileStatement(WhileStatement node) {
    _loop(node, node.body, []);
    super.visitWhileStatement(node);
  }

  @override
  void visitDoStatement(DoStatement node) {
    _loop(node, node.body, []);
    super.visitDoStatement(node);
  }

  @override
  void visitBlock(Block node) {
    final entry = _entries[node];
    int? before = entry?.$1;
    for (final (index, statement) in node.statements.indexed) {
      final line = lineOf(statement.offset);
      if (index == 0 && entry != null) {
        final values = [for (final name in entry.$2) '${_quoted(name)}, $name'].join(', ');
        insert(statement.offset, 0, 'worlds_trace.enter(${entry.$1}, [$values]);');
      }
      if (line != before) insert(statement.offset, 1, 'worlds_trace.line($line);');
      for (final name in _variablesSet(statement)) {
        insert(statement.end, 0, 'worlds_trace.changed($line, ${_quoted(name)}, $name);');
      }
      before = line;
    }
    super.visitBlock(node);
  }

  // The local variables that a statement declares with a value, assigns to,
  // or adds or takes one from.
  List<String> _variablesSet(Statement statement) {
    if (statement is VariableDeclarationStatement) {
      return [for (final v in statement.variables.variables) if (v.initializer != null) v.name.lexeme];
    }
    if (statement is ExpressionStatement) {
      final expression = statement.expression;
      final target = switch (expression) {
        AssignmentExpression() => expression.leftHandSide,
        PostfixExpression() => expression.operand,
        PrefixExpression() when expression.operator.lexeme == '++' || expression.operator.lexeme == '--' =>
          expression.operand,
        _ => null,
      };
      if (target is SimpleIdentifier) return [target.name];
    }
    return [];
  }
}
