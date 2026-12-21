"""
Builds SQL_Workbench.html: one self-contained file with
  - sql.js (SQLite compiled to WebAssembly, MIT licence) - scripts/vendor/sql-wasm-inline.js
  - the database data/ecommerce.db (gzip + base64)
  - CodeMirror 5 editor (MIT licence) with SQL highlighting and autocomplete
  - all project queries from sql/01..04 for the "Open a project query" menu

Run:  python3 scripts/build_sql_tool.py   (after build_db.py)
"""
import base64
import gzip
import json
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FILES = ["01_data_quality.sql", "02_business_questions.sql", "03_kpis.sql", "04_summary_report.sql"]
TITLE_RE = re.compile(r"^--\s*((?:DQ\d+|Q\d+|KPI \d+|Report [A-Z])\.?.*)$", re.M)


def split_queries(text):
    """Split a .sql file into queries. A query = text up to a ';' at the end of a line."""
    chunks = re.split(r";[ \t]*\n", text)
    out = []
    for c in chunks:
        m = TITLE_RE.search(c)
        if not m:
            continue
        body = c[m.start():].strip() + ";"
        out.append({"title": m.group(1).strip().strip('"'), "sql": body})
    return out


def main():
    queries = []
    for f in FILES:
        with open(os.path.join(ROOT, "sql", f), encoding="utf-8") as fh:
            for q in split_queries(fh.read()):
                q["file"] = f
                queries.append(q)

    with open(os.path.join(ROOT, "data", "ecommerce.db"), "rb") as fh:
        db_b64 = base64.b64encode(gzip.compress(fh.read(), 9)).decode()
    with open(os.path.join(ROOT, "scripts", "vendor", "sql-wasm-inline.js"), encoding="utf-8") as fh:
        sqljs = fh.read()
    with open(os.path.join(ROOT, "scripts", "sql_tool_template.html"), encoding="utf-8") as fh:
        html = fh.read()

    cm_dir = os.path.join(ROOT, "scripts", "vendor", "codemirror")
    def cm(*names):
        return "\n".join(open(os.path.join(cm_dir, n), encoding="utf-8").read() for n in names)
    cm_css = cm("codemirror.css", "show-hint.css")
    cm_js = cm("codemirror.js", "sql.js", "show-hint.js", "matchbrackets.js", "closebrackets.js")

    queries_json = json.dumps(queries, ensure_ascii=False).replace("</", "<\\/")
    html = (html.replace("/*__CM_CSS__*/", cm_css)
                .replace("/*__CM_JS__*/", cm_js)
                .replace("/*__SQLJS__*/", sqljs)
                .replace("/*__DB__*/", db_b64)
                .replace("/*__QUERIES__*/", queries_json))
    out = os.path.join(ROOT, "SQL_Workbench.html")
    with open(out, "w", encoding="utf-8") as fh:
        fh.write(html)
    print(len(queries), "queries;", round(os.path.getsize(out) / 1e6, 1), "MB ->", out)


if __name__ == "__main__":
    main()
