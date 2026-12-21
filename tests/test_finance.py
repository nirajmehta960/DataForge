from dfgen.finance import generate_finance
from dfgen.rng import Streams


def test_finance_generates_all_seven_tables(small_settings, master, price_book, demand, result):
    from dfgen.pipeline import sales_tables

    truth = master.tables | result.tables | sales_tables(small_settings, demand, result)
    fin = generate_finance(small_settings, truth, price_book, Streams(small_settings.seed))
    assert set(fin) == {
        "fin.customer_invoice",
        "fin.customer_receipt",
        "fin.supplier_invoice",
        "fin.supplier_invoice_line",
        "fin.supplier_payment",
        "fin.operating_expense",
        "fin.budget",
    }
    assert len(fin["fin.customer_invoice"]) == len(truth["sales.shipment"])
    assert len(fin["fin.operating_expense"]) == 6 * 24 * 4
    assert len(fin["fin.budget"]) == 7 * 24


def test_consumer_receipts_match_order_date(small_settings, master, price_book, demand, result):
    from dfgen.pipeline import sales_tables

    truth = master.tables | result.tables | sales_tables(small_settings, demand, result)
    fin = generate_finance(small_settings, truth, price_book, Streams(small_settings.seed))
    inv = fin["fin.customer_invoice"].set_index("customer_invoice_id")
    rcpt = fin["fin.customer_receipt"]
    sh = truth["sales.shipment"].set_index("shipment_id")
    orders = truth["sales.sales_order"].set_index("order_id")
    cust_seg = truth["sales.customer"].set_index("customer_id")["segment"]
    order_id = rcpt["customer_invoice_id"].map(inv["shipment_id"]).map(sh["order_id"])
    seg = order_id.map(orders["customer_id"]).map(cust_seg)
    order_date = order_id.map(orders["order_datetime"]).dt.date
    cons = seg.eq("CONSUMER")
    assert (rcpt.loc[cons, "receipt_date"] == order_date.loc[cons]).all()
