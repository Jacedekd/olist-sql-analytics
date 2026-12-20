"""Creates Manager_Memo.docx. Needs:  pip install python-docx"""
import os
from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
BLUE = RGBColor(0x1F, 0x3A, 0x5F)

doc = Document()
sec = doc.sections[0]
sec.top_margin = sec.bottom_margin = Cm(1.8)
sec.left_margin = sec.right_margin = Cm(2.0)
st = doc.styles["Normal"]
st.font.name = "Calibri"
st.font.size = Pt(10.5)
st.paragraph_format.space_after = Pt(3)


def h(text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(8)
    p.paragraph_format.space_after = Pt(3)
    r = p.add_run(text)
    r.bold = True
    r.font.size = Pt(12)
    r.font.color.rgb = BLUE


def para(text, bold_lead=None):
    p = doc.add_paragraph()
    if bold_lead:
        p.add_run(bold_lead).bold = True
    p.add_run(text)
    return p


def bullet(text, bold_lead=None, style="List Bullet"):
    p = doc.add_paragraph(style=style)
    p.paragraph_format.space_after = Pt(2)
    if bold_lead:
        p.add_run(bold_lead).bold = True
    p.add_run(text)


def shade(cell, hex_color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), hex_color)
    tcPr.append(shd)


# ---------------- header ----------------
t = doc.add_paragraph()
r = t.add_run("MEMO")
r.bold = True
r.font.size = Pt(18)
r.font.color.rgb = BLUE
for k, v in [("To:", "Head of Operations, Olist marketplace"),
             ("From:", "Azizbek Kazakbaev, Business Analyst"),
             ("Date:", "21 December 2026"),
             ("Subject:", "Sales growth is strong, but late deliveries and weak loyalty put it at risk")]:
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(0)
    p.add_run(f"{k} ").bold = True
    p.add_run(v)

h("Summary")
para("I analysed 99,441 real orders from the Olist marketplace (Brazil, Sep 2016 – Oct 2018) with SQL. "
     "Sales more than doubled: January–August 2018 revenue was BRL 7.2 M, +141% compared with the same months of 2017. "
     "But the business grows only by winning new customers: just 3% of customers ever order a second time. "
     "The main thing that makes customers unhappy is late delivery: a late order gets an average review of "
     "2.6 out of 5, an on-time order gets 4.3. As volume grew, on-time delivery fell from 95.8% to 90.6%.")

h("Key performance indicators")
rows = [
    ("KPI", "Value", "Why it matters"),
    ("Revenue (delivered orders)", "BRL 13.2 M", "Size of the business. Jan–Aug 2018 vs 2017: +141%."),
    ("Average order value", "BRL 137", "Money per order. Flat (+0.5%): growth comes from more orders, not bigger ones."),
    ("On-time delivery rate", "91.9%", "Share of orders delivered by the promised date. Main driver of satisfaction."),
    ("Average review score", "4.09 / 5", "Customer satisfaction. 14.6% of reviews are negative (1–2 stars)."),
    ("Repeat customer rate", "3.0%", "Share of customers with 2+ orders. Very low: almost no loyalty."),
    ("Lost order rate", "1.2%", "Canceled or unavailable orders. Low and improving (1.8% → 0.9%)."),
]
tbl = doc.add_table(rows=len(rows), cols=3)
tbl.style = "Table Grid"
tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
widths = [Cm(4.6), Cm(2.4), Cm(10.0)]
for i, row in enumerate(rows):
    for j, val in enumerate(row):
        c = tbl.cell(i, j)
        c.width = widths[j]
        c.text = ""
        run = c.paragraphs[0].add_run(val)
        run.font.size = Pt(9.5)
        c.paragraphs[0].paragraph_format.space_after = Pt(0)
        if i == 0:
            run.bold = True
            run.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
            shade(c, "1F3A5F")
        elif j == 1:
            run.bold = True

h("Findings")
bullet(" 8.1% of delivered orders arrive late. These orders get an average score of 2.57 and 54% of them get a "
       "1–2 star review, compared with 9% for on-time orders (Q4). Late deliveries jumped during the peaks: "
       "14% in November 2017 (Black Friday) and 21% in March 2018. In Q1 2018 the average score fell to 3.94.",
       "Late delivery is the main reason for bad reviews.")
bullet(" São Paulo state gives 38% of revenue and gets orders in 8.8 days (5.9% late). Rio de Janeiro (13.5% late), "
       "Bahia (14%), Ceará (15%) and Maranhão (20%) are served much worse, with 15–24 days delivery (Q3).",
       "Delivery quality depends strongly on the region.")
bullet(" Only 2,801 of 93,358 customers (3.0%) bought again; the second order comes after 81 days on average (Q5). "
       "Almost all revenue must be won again with new customers each month.",
       "Customers do not come back.")
bullet(" The top 10% of sellers (297 shops) make 67% of revenue (Q6), and the top 10 categories make 62% (Q2), led by "
       "health & beauty, watches & gifts and bed & bath. Losing a few big sellers would hurt a lot.",
       "Revenue is concentrated.")
bullet(" 77% of orders are paid by credit card. Orders paid in 6+ installments are worth BRL 304 on average, "
       "three times more than one-time card payments (BRL 101) (Q7).",
       "Installments go with big orders.")
bullet(" Office furniture has the lowest score of the big categories (3.65), although its late rate (9%) is normal. "
       "The problem there is the product or its description, not the delivery (Q8).",
       "One category has a product problem.")

h("Recommendations")
bullet(" Before Black Friday and other peaks, agree extra capacity with carriers and set a 'ship within 2 days' "
       "rule for sellers. Target: on-time rate back to 95%+. Each late order we prevent is worth about "
       "1.7 review points.", "Fix late deliveries first.", "List Number")
bullet(" For RJ, BA, CE, MA and other north-east states, test a second warehouse or a regional carrier and show a "
       "realistic delivery date at checkout.", "Focus on the weak regions.", "List Number")
bullet(" Send an e-mail with a personal discount 30–60 days after delivery (before the typical 81-day gap), only "
       "to customers who gave 4–5 stars. Goal: repeat rate from 3% to 5%.", "Start a simple loyalty programme.", "List Number")
bullet(" Give the top 300 sellers an account manager and monitor their late rate monthly; warn sellers "
       "whose late rate is above 15%.", "Protect the key sellers.", "List Number")
bullet(" Show 'pay in up to 10 installments' on expensive products (furniture, watches, computers) and review "
       "product pages and quality in office furniture.", "Use installments to raise order value.", "List Number")

h("Limits of this analysis")
bullet(" Data is from 2016–2018 and from one marketplace in Brazil; customer behaviour may be different today.")
bullet(" Revenue = product price only. There is no data on costs, margins or marketing spend, so we cannot "
       "measure profit.")
bullet(" The link between late delivery and low scores is a strong correlation, not a proven cause; an A/B test "
       "of the recommendations would confirm the effect.")
bullet(" Data quality: 610 products have no category, 789 review IDs are duplicated, 775 orders have no items, "
       "and Sep 2016 and Sep–Oct 2018 are incomplete months. These were handled in the SQL (see README).")

out = os.path.join(ROOT, "Manager_Memo.docx")
doc.save(out)
print("saved", out)
