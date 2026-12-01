-- The revenue report groups delivered orders by the day they were delivered,
-- not the day they were created, so the delivery instant gets its own column.

-- AlterTable
ALTER TABLE "orders" ADD COLUMN     "delivered_at" TIMESTAMPTZ(3);

-- Backfill: the delivery instant is the first STATUS_CHANGED → DELIVERED
-- event; orders without one fall back to updated_at (delivered orders are
-- locked, so updated_at is the moment they were finalised).
UPDATE orders o
SET delivered_at = COALESCE(
  (SELECT MIN(e.created_at) FROM order_events e
    WHERE e.order_id = o.id AND e.type = 'STATUS_CHANGED' AND e.to_status = 'DELIVERED'),
  o.updated_at)
WHERE o.status = 'DELIVERED';

-- Exactly the delivered orders have a delivery date. Added after the backfill
-- so existing rows already satisfy it.
ALTER TABLE orders ADD CONSTRAINT orders_delivered_at_matches_status
  CHECK ((status = 'DELIVERED') = (delivered_at IS NOT NULL));

-- CreateIndex
CREATE INDEX "orders_status_delivered_at_idx" ON "orders"("status", "delivered_at");
