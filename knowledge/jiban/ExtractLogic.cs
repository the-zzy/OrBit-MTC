using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;
using Microsoft.CodeAnalysis.CSharp.Syntax;
using Microsoft.SqlServer.TransactSql.ScriptDom;

namespace JibanLogic
{
    public static class ExtractLogic
    {
        public static void Run(string root, string output)
        {
            var sqlParser = new TSql160Parser(true);
            var scriptRoot = Path.Combine(root, "scripts-export");
            string temporary = output + ".partial";
            int sqlFiles = 0, scripts = 0, issues = 0;
            using (var writer = new StreamWriter(temporary, false, new UTF8Encoding(false)))
            {
                writer.WriteLine("file\tline\tend\tkind\tscope\ttext");
                foreach (string path in Directory.EnumerateFiles(Path.Combine(root, "snapshot", "sql"), "*.sql", SearchOption.AllDirectories))
                {
                    string source = File.ReadAllText(path, Encoding.UTF8);
                    var file = new Evidence(writer, Relative(root, path));
                    IList<ParseError> errors;
                    using (var reader = new StringReader(source))
                    {
                        var tree = sqlParser.Parse(reader, out errors);
                        file.Write(1, 1, "source", "", "");
                        if (errors.Count != 0) ++issues;
                        foreach (var error in errors)
                            file.Write(error.Line, error.Line, "parse-error", "", error.Message);
                        if (tree != null) tree.Accept(new SqlVisitor(source, file));
                    }
                    ++sqlFiles;
                }
                foreach (string path in Directory.EnumerateFiles(scriptRoot, "*.cs", SearchOption.AllDirectories))
                {
                    var file = new Evidence(writer, Relative(root, path));
                    var tree = CSharpSyntaxTree.ParseText(File.ReadAllText(path, Encoding.UTF8));
                    file.Write(1, 1, "source", "", "");
                    foreach (var issue in tree.GetDiagnostics())
                    {
                        if (issue.Severity != DiagnosticSeverity.Error) continue;
                        int line = issue.Location.GetLineSpan().StartLinePosition.Line + 1;
                        file.Write(line, line, "parse-error", "", issue.GetMessage(CultureInfo.InvariantCulture));
                    }
                    new ScriptVisitor(file).Visit(tree.GetRoot());
                    ++scripts;
                }
            }
            File.Move(temporary, output, true);
            Console.WriteLine("Parsed {0} SQL files and {1} C# scripts, {2} SQL files with syntax diagnostics.", sqlFiles, scripts, issues);
        }

        private static string Relative(string root, string path)
        {
            return Path.GetRelativePath(root, path).Replace('\\', '/');
        }
    }

    internal sealed class Evidence
    {
        private readonly TextWriter writer;
        private readonly string file;
        private static readonly Regex spaces = new Regex(@"[\t\r\n ]+");

        internal Evidence(TextWriter writer, string file)
        {
            this.writer = writer;
            this.file = file;
        }

        internal void Write(int line, int end, string kind, string scope, string text)
        {
            string compact = spaces.Replace(text, " ").Trim();
            if (compact.Length > 720) compact = compact.Substring(0, 720) + " …";
            writer.WriteLine("{0}\t{1}\t{2}\t{3}\t{4}\t{5}", file, line, end, kind, scope, compact);
        }
    }

    internal sealed class SqlVisitor : TSqlFragmentVisitor
    {
        private readonly string source;
        private readonly Evidence file;
        private readonly List<string> scope = new List<string>();
        private static readonly Regex outputs = new Regex("message|error|msg|result", RegexOptions.IgnoreCase);

        internal SqlVisitor(string source, Evidence file)
        {
            this.source = source;
            this.file = file;
        }

        private string Text(TSqlFragment node)
        {
            if (node == null || node.StartOffset < 0 || node.FragmentLength < 0 ||
                node.StartOffset + node.FragmentLength > source.Length) return "";
            return source.Substring(node.StartOffset, node.FragmentLength);
        }

        private void Emit(string kind, TSqlFragment node, TSqlFragment fragment = null)
        {
            if (node == null || node.StartLine <= 0) return;
            var lines = node.ScriptTokenStream;
            int end = node.LastTokenIndex >= 0 && lines != null && node.LastTokenIndex < lines.Count
                ? lines[node.LastTokenIndex].Line : node.StartLine;
            file.Write(node.StartLine, end, kind, String.Join(" / ", scope), Text(fragment ?? node));
        }

        private void Scoped(string branch, int line, TSqlFragment body)
        {
            if (body == null) return;
            scope.Add(branch + " L" + line);
            body.Accept(this);
            scope.RemoveAt(scope.Count - 1);
        }

        public override void ExplicitVisit(Microsoft.SqlServer.TransactSql.ScriptDom.IfStatement node)
        {
            Emit("condition", node, node.Predicate);
            Scoped("IF", node.StartLine, node.ThenStatement);
            Scoped("ELSE", node.StartLine, node.ElseStatement);
        }

        public override void ExplicitVisit(Microsoft.SqlServer.TransactSql.ScriptDom.WhileStatement node)
        {
            Emit("loop", node, node.Predicate);
            Scoped("WHILE", node.StartLine, node.Statement);
        }

        public override void ExplicitVisit(TryCatchStatement node)
        {
            Scoped("TRY", node.StartLine, node.TryStatements);
            Scoped("CATCH", node.StartLine, node.CatchStatements);
        }

        public override void ExplicitVisit(ProcedureParameter node) { Emit("parameter", node); }
        private static IEnumerable<NamedTableReference> NamedTables(IEnumerable<TableReference> tables)
        {
            foreach (var table in tables)
            {
                if (table is NamedTableReference named)
                    yield return named;
                else if (table is JoinTableReference join)
                {
                    foreach (var child in NamedTables(new[] { join.FirstTableReference, join.SecondTableReference }))
                        yield return child;
                }
                else if (table is JoinParenthesisTableReference nested)
                {
                    foreach (var child in NamedTables(new[] { nested.Join }))
                        yield return child;
                }
            }
        }

        private void EmitTarget(string action, TSqlFragment node, TableReference target, FromClause from = null)
        {
            if (!(target is NamedTableReference named) || named.SchemaObject == null) return;
            var name = named.SchemaObject;
            if (name.Identifiers.Count == 1 && from != null)
            {
                NamedTableReference matched = null;
                foreach (var table in NamedTables(from.TableReferences))
                    if (String.Equals(table.Alias?.Value, name.BaseIdentifier?.Value, StringComparison.OrdinalIgnoreCase))
                    {
                        if (matched != null) return;
                        matched = table;
                    }
                if (matched != null) name = matched.SchemaObject;
            }
            Emit(action + "-target", node, name);
        }

        public override void ExplicitVisit(InsertStatement node)
        {
            Emit("insert", node);
            EmitTarget("insert", node, node.InsertSpecification.Target);
        }

        public override void ExplicitVisit(UpdateStatement node)
        {
            Emit("update", node);
            EmitTarget("update", node, node.UpdateSpecification.Target, node.UpdateSpecification.FromClause);
        }

        public override void ExplicitVisit(DeleteStatement node)
        {
            Emit("delete", node);
            EmitTarget("delete", node, node.DeleteSpecification.Target, node.DeleteSpecification.FromClause);
        }

        public override void ExplicitVisit(MergeStatement node)
        {
            Emit("merge", node);
            EmitTarget("merge", node, node.MergeSpecification.Target);
        }

        public override void ExplicitVisit(TruncateTableStatement node)
        {
            Emit("delete", node);
            if (node.TableName != null) Emit("delete-target", node, node.TableName);
        }

        public override void ExplicitVisit(ExecuteStatement node)
        {
            Emit("call", node);
            var spec = node.ExecuteSpecification;
            if (spec?.ExecutableEntity is ExecutableProcedureReference proc &&
                spec.LinkedServer == null && proc.AdHocDataSource == null &&
                proc.ProcedureReference?.ProcedureReference?.Name is SchemaObjectName name)
                Emit("call-target", node, name);
        }
        public override void ExplicitVisit(ReturnStatement node) { Emit("return", node); }
        public override void ExplicitVisit(ThrowStatement node) { Emit("error", node); }
        public override void ExplicitVisit(RaiseErrorStatement node) { Emit("error", node); }
        public override void ExplicitVisit(BeginTransactionStatement node) { Emit("transaction", node); }
        public override void ExplicitVisit(CommitTransactionStatement node) { Emit("transaction", node); }
        public override void ExplicitVisit(RollbackTransactionStatement node) { Emit("transaction", node); }
        public override void ExplicitVisit(CreateTableStatement node) { Emit("schema", node); }
        public override void ExplicitVisit(DropTableStatement node) { Emit("schema", node); }
        public override void ExplicitVisit(AlterTableStatement node) { Emit("schema", node); }

        public override void ExplicitVisit(SelectStatement node)
        {
            var query = node.QueryExpression as QuerySpecification;
            bool assignment = false;
            if (query != null)
                foreach (var element in query.SelectElements)
                    if (element is SelectSetVariable) { assignment = true; break; }
            Emit(node.Into != null ? "select-into" : assignment ? "select-assign" : "select", node);
            if (node.Into != null) Emit("select-into-target", node, node.Into);
            node.AcceptChildren(this);
        }

        public override void ExplicitVisit(QuerySpecification node)
        {
            if (node.WhereClause != null) Emit("where", node.WhereClause);
            if (node.HavingClause != null) Emit("where", node.HavingClause);
            node.AcceptChildren(this);
        }

        public override void ExplicitVisit(SetVariableStatement node)
        {
            if (node.Variable != null && outputs.IsMatch(node.Variable.Name)) Emit("message", node);
        }
    }

    internal sealed class ScriptVisitor : CSharpSyntaxWalker
    {
        private readonly Evidence file;
        private readonly List<string> scope = new List<string>();

        internal ScriptVisitor(Evidence file)
        {
            this.file = file;
        }

        private int Line(SyntaxNode node)
        {
            return node.GetLocation().GetLineSpan().StartLinePosition.Line + 1;
        }

        private void Emit(string kind, SyntaxNode node, string text)
        {
            var lines = node.GetLocation().GetLineSpan();
            file.Write(lines.StartLinePosition.Line + 1, lines.EndLinePosition.Line + 1,
                kind, String.Join(" / ", scope), text);
        }

        private void Scoped(string label, SyntaxNode body)
        {
            if (body == null) return;
            scope.Add(label);
            Visit(body);
            scope.RemoveAt(scope.Count - 1);
        }

        public override void VisitMethodDeclaration(MethodDeclarationSyntax node)
        {
            string signature = node.ReturnType + " " + node.Identifier.Text + node.ParameterList;
            Emit("method", node, signature);
            Scoped(node.Identifier.Text + " L" + Line(node), (SyntaxNode)node.Body ?? node.ExpressionBody);
        }

        public override void VisitIfStatement(IfStatementSyntax node)
        {
            Emit("condition", node.Condition, node.Condition.ToString());
            Scoped("if L" + Line(node), node.Statement);
            if (node.Else != null) Scoped("else L" + Line(node), node.Else.Statement);
        }

        public override void VisitSwitchSection(SwitchSectionSyntax node)
        {
            string labels = node.Labels.ToString();
            Emit("case", node, labels);
            scope.Add("case L" + Line(node));
            base.VisitSwitchSection(node);
            scope.RemoveAt(scope.Count - 1);
        }

        public override void VisitExpressionStatement(ExpressionStatementSyntax node)
        {
            var expression = node.Expression;
            if (expression.IsKind(SyntaxKind.AddAssignmentExpression) ||
                expression.IsKind(SyntaxKind.SubtractAssignmentExpression))
                Emit("script-assignment", node, node.ToString());
            base.VisitExpressionStatement(node);
        }

        public override void VisitInvocationExpression(InvocationExpressionSyntax node)
        {
            Emit("script-call", node, node.ToString());
            base.VisitInvocationExpression(node);
        }

        public override void VisitLiteralExpression(LiteralExpressionSyntax node)
        {
            if (node.IsKind(SyntaxKind.StringLiteralExpression) &&
                Regex.IsMatch(node.Token.ValueText, @"\b(?:EXEC(?:UTE)?|SELECT|INSERT|UPDATE|DELETE)\b", RegexOptions.IgnoreCase))
                Emit("script-sql", node, node.Token.ValueText);
        }

        public override void VisitReturnStatement(ReturnStatementSyntax node) { Emit("return", node, node.ToString()); }
        public override void VisitThrowStatement(ThrowStatementSyntax node) { Emit("error", node, node.ToString()); }
    }
}
