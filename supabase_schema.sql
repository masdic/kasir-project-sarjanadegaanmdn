-- ============================================================================
-- SKEMA DATABASE CLOUD SUPABASE - SARJANA DEGAN POS MADIUN
-- Jalankan seluruh script ini di: Supabase Dashboard -> SQL Editor -> New Query
-- ============================================================================

-- 1. Tabel Transaksi (Nota Penjualan dari Cabang 1 & Cabang 2)
CREATE TABLE IF NOT EXISTS public.transactions (
  id BIGSERIAL PRIMARY KEY,
  invoice_number TEXT UNIQUE NOT NULL,
  transaction_date TIMESTAMPTZ NOT NULL,
  total_amount INTEGER NOT NULL DEFAULT 0,
  paid_amount INTEGER NOT NULL DEFAULT 0,
  change_amount INTEGER NOT NULL DEFAULT 0,
  payment_method TEXT NOT NULL,
  cashier_name TEXT NOT NULL DEFAULT 'Staf Kasir',
  outlet_code TEXT NOT NULL DEFAULT 'SD01',
  is_voided BOOLEAN NOT NULL DEFAULT FALSE,
  voided_at TIMESTAMPTZ,
  void_reason TEXT,
  voided_by TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.transactions
  ADD COLUMN IF NOT EXISTS is_voided BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS voided_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS void_reason TEXT,
  ADD COLUMN IF NOT EXISTS voided_by TEXT;

-- 2. Tabel Rincian Item Nota (untuk hitung HPP / Laba Kotor di HP Owner)
CREATE TABLE IF NOT EXISTS public.transaction_items (
  id BIGSERIAL PRIMARY KEY,
  item_key TEXT UNIQUE NOT NULL,
  invoice_number TEXT NOT NULL REFERENCES public.transactions(invoice_number) ON DELETE CASCADE,
  product_code TEXT NOT NULL DEFAULT '',
  product_name TEXT NOT NULL,
  price_at_sale INTEGER NOT NULL DEFAULT 0,
  cost_price INTEGER NOT NULL DEFAULT 0,
  quantity INTEGER NOT NULL DEFAULT 1,
  subtotal INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Tabel Pengeluaran Kas Kecil Lapak (Es Batu, Plastik, dll.)
CREATE TABLE IF NOT EXISTS public.expenses (
  id BIGSERIAL PRIMARY KEY,
  client_key TEXT UNIQUE NOT NULL,
  expense_date TIMESTAMPTZ NOT NULL,
  outlet_code TEXT NOT NULL DEFAULT 'SD01',
  category TEXT NOT NULL,
  amount INTEGER NOT NULL DEFAULT 0,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 4. Tabel Stok Terkini Per Cabang (Snapshot Stok dari Tablet Cabang 1 & 2)
CREATE TABLE IF NOT EXISTS public.branch_stocks (
  id BIGSERIAL PRIMARY KEY,
  stock_key TEXT UNIQUE NOT NULL, -- format: SD01_SD-012
  outlet_code TEXT NOT NULL,
  product_code TEXT NOT NULL,
  product_name TEXT NOT NULL,
  unit TEXT NOT NULL DEFAULT 'Pcs',
  stock INTEGER NOT NULL DEFAULT 0,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Index untuk mempercepat filter per tanggal & per cabang di HP Owner
CREATE INDEX IF NOT EXISTS idx_tx_date_outlet ON public.transactions (transaction_date, outlet_code);
CREATE INDEX IF NOT EXISTS idx_exp_date_outlet ON public.expenses (expense_date, outlet_code);
CREATE INDEX IF NOT EXISTS idx_items_invoice ON public.transaction_items (invoice_number);

-- Aktifkan akses API untuk aplikasi POS (Anon Key)
-- Catatan: Untuk tahap produksi lanjut, bisa diperketat dengan Supabase Auth.
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transaction_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.branch_stocks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow POS access transactions" ON public.transactions;
CREATE POLICY "Allow POS access transactions" ON public.transactions FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow POS access transaction_items" ON public.transaction_items;
CREATE POLICY "Allow POS access transaction_items" ON public.transaction_items FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow POS access expenses" ON public.expenses;
CREATE POLICY "Allow POS access expenses" ON public.expenses FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow POS access branch_stocks" ON public.branch_stocks;
CREATE POLICY "Allow POS access branch_stocks" ON public.branch_stocks FOR ALL USING (true) WITH CHECK (true);
