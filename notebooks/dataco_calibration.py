"""Print every DataCo figure used to calibrate dfgen (synthetic data plan section 12)."""

import sys
from pathlib import Path

import pandas as pd

path = Path(sys.argv[1] if len(sys.argv) > 1 else "data/raw/dataco/DataCoSupplyChainDataset.csv")
df = pd.read_csv(path, encoding="latin-1")
orders = df.drop_duplicates("Order Id")


def share(series: pd.Series) -> pd.Series:
    return (series.value_counts(normalize=True) * 100).round(1)


print("a. Shipping-mode shares (percent of orders)")
print(share(orders["Shipping Mode"]).to_string())

print("\nb. Promised days per mode")
print(df.groupby("Shipping Mode")["Days for shipment (scheduled)"].agg(["min", "max"]).to_string())

print("\nc. Late deliveries (percent of orders), overall and by mode")
late = orders["Delivery Status"].eq("Late delivery")
print(round(late.mean() * 100, 1))
print((late.groupby(orders["Shipping Mode"]).mean() * 100).round(1).to_string())
print(
    "First Class actual days:",
    sorted(df.loc[df["Shipping Mode"].eq("First Class"), "Days for shipping (real)"].unique()),
)

print("\nd. Lines per order")
lines = df.groupby("Order Id").size()
print("average", round(lines.mean(), 2))
print(share(lines).sort_index().to_string())

print("\ne. Units per line (percent of lines)")
print(share(df["Order Item Quantity"]).sort_index().to_string())

print("\nf. Discount rates (percent of lines)")
print(share(df["Order Item Discount Rate"].round(2)).sort_index().to_string())

print("\ng. Customer segments (percent of orders)")
print(share(orders["Customer Segment"]).to_string())

print("\nh. Implied cost as a share of price, median per product (percent)")
cost = (df["Order Item Total"] - df["Order Profit Per Order"]) / df["Order Item Total"]
median = (cost.groupby(df["Product Name"]).median() * 100).round(1)
print("range", median.quantile(0.1), "to", median.quantile(0.9), "(10th to 90th percentile)")
print("extremes", median.min(), "to", median.max())

print("\ni. Canceled and suspected-fraud orders (percent of orders)")
print(share(orders["Order Status"]).loc[["CANCELED", "SUSPECTED_FRAUD"]].to_string())

print("\nj. Share of sales from the top ten products (percent)")
ordered = pd.to_datetime(df["order date (DateOrders)"])
for label, rows in [
    ("whole file", df),
    ("2015-01 to 2017-09", df[(ordered >= "2015-01-01") & (ordered < "2017-10-01")]),
]:
    sales = rows.groupby("Product Name")["Sales"].sum().sort_values(ascending=False)
    print(label, round(sales.head(10).sum() / sales.sum() * 100, 1))
