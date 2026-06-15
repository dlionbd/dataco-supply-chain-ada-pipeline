import pandas as pd
from sqlalchemy import create_engine

# ścieżka do CSV (uruchamiamy z roota projektu)
CSV_PATH = 'DataCoSupplyChainDataset.csv'
DB_URL = 'postgresql://dataco:dataco@localhost:5432/supply_chain'

print("Loading CSV...")
df = pd.read_csv(CSV_PATH, encoding='latin-1')
print(f"  Loaded {len(df):,} rows, {len(df.columns)} columns")

print("Parsing dates...")
df['order_date'] = pd.to_datetime(df['order date (DateOrders)'])
df['shipping_date'] = pd.to_datetime(df['shipping date (DateOrders)'])

print("Engineering features...")
df['delivery_delay_days'] = df['Days for shipping (real)'] - df['Days for shipment (scheduled)']
df['was_late'] = (df['delivery_delay_days'] > 0).astype(int)

print("Cleaning column names...")
df.columns = [c.replace(' ', '_').replace('(', '').replace(')', '').lower() for c in df.columns]

print("Dropping PII columns...")
cols_to_drop = ['customer_email', 'customer_password', 'customer_fname', 'customer_lname',
                'customer_street', 'customer_zipcode', 'product_image']
df = df.drop(columns=[c for c in cols_to_drop if c in df.columns])
print(f"  Final shape: {df.shape}")

print("Loading to PostgreSQL...")
engine = create_engine(DB_URL)
df.to_sql('orders_raw', engine, if_exists='replace', index=False,
          chunksize=10000, method='multi')

print(f"OK — {len(df):,} rows loaded to orders_raw")