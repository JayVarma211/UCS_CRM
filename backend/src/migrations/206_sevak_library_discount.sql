-- 206_sevak_library_discount.sql
-- Manual discount recorded while verifying a Sevak Library payment. The
-- membership_fee column stores the final (discounted) amount collected, and
-- discount_amount keeps the reduction for display and audit.

ALTER TABLE public.applications
  ADD COLUMN IF NOT EXISTS discount_amount NUMERIC NOT NULL DEFAULT 0;
