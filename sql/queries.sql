-- PharmMedian: sample queries (PostgreSQL)

-- 1. Batches per workflow status (GROUP BY)
SELECT current_status, COUNT(*) AS batches, SUM(quantity) AS total_units
FROM batches GROUP BY current_status ORDER BY batches DESC;

-- 2. Expired batches that have no return request yet (LEFT JOIN + IS NULL)
SELECT b.batch_number, m.name AS medicine, b.expiry_date
FROM batches b
JOIN medicines m ON m.id = b.medicine_id
LEFT JOIN return_requests r ON r.batch_id = b.id
WHERE b.expiry_date < CURRENT_DATE AND r.id IS NULL;

-- 3. Return requests with medicine, manufacturer and distributor (multi-table JOIN)
SELECT r.id, b.batch_number, m.name AS medicine,
       mf.organization_name AS manufacturer,
       d.organization_name AS distributor, r.declared_quantity, r.status
FROM return_requests r
JOIN batches b   ON b.id = r.batch_id
JOIN medicines m ON m.id = b.medicine_id
JOIN users mf    ON mf.id = m.manufacturer_id
JOIN users d     ON d.id = r.distributor_id;

-- 4. Disputes with quantity shortfall (declared vs received)
SELECT b.batch_number, x.declared_qty, x.received_qty,
       x.declared_qty - x.received_qty AS shortfall, x.status
FROM disputes x JOIN batches b ON b.id = x.batch_id
WHERE x.declared_qty <> x.received_qty
ORDER BY shortfall DESC;

-- 5. Disputes per distributor (aggregate across joins)
SELECT d.organization_name, COUNT(DISTINCT x.id) AS disputes
FROM disputes x
JOIN return_requests r ON r.batch_id = x.batch_id
JOIN users d ON d.id = r.distributor_id
GROUP BY d.organization_name ORDER BY disputes DESC;

-- 6. Destroyed batches with no verified certificate (compliance gap)
SELECT b.batch_number, dr.quantity_destroyed
FROM batches b
JOIN destruction_records dr ON dr.batch_id = b.id
WHERE NOT EXISTS (
  SELECT 1 FROM certificates c WHERE c.batch_id = b.id AND c.is_verified
);

-- 7. Certificate quantity does not match quantity destroyed (subquery)
SELECT c.certificate_number, c.quantity AS certified,
       (SELECT SUM(quantity_destroyed) FROM destruction_records WHERE batch_id = c.batch_id) AS destroyed
FROM certificates c
WHERE c.quantity <> (SELECT SUM(quantity_destroyed) FROM destruction_records WHERE batch_id = c.batch_id);

-- 8. Full lifecycle timeline of one batch (change batch_number)
SELECT w.created_at, u.username, w.event_type, w.from_status, w.to_status
FROM workflow_events w
JOIN batches b ON b.id = w.batch_id
JOIN users u   ON u.id = w.actor_id
WHERE b.batch_number = 'BATCH-001'
ORDER BY w.created_at;

-- 9. Unacknowledged HIGH/CRITICAL alerts per batch
SELECT b.batch_number, a.severity, a.title
FROM alerts a JOIN batches b ON b.id = a.batch_id
WHERE NOT a.is_acknowledged AND a.severity IN ('HIGH','CRITICAL');

-- 10. Broken audit hash chain (each row's previous_hash should equal prior row's current_hash)
SELECT id, batch_id FROM (
  SELECT id, batch_id, previous_hash,
         LAG(current_hash) OVER (PARTITION BY batch_id ORDER BY id) AS expected_prev
  FROM audit_log
) t
WHERE expected_prev IS NOT NULL AND previous_hash <> expected_prev;

-- 11. Average days from first event to CLOSED, per medicine (window/aggregate)
SELECT m.name,
       ROUND(AVG(EXTRACT(EPOCH FROM (done.created_at - first.created_at)) / 86400)::numeric, 1) AS avg_days
FROM batches b
JOIN medicines m ON m.id = b.medicine_id
JOIN LATERAL (SELECT MIN(created_at) AS created_at FROM workflow_events WHERE batch_id = b.id) first ON TRUE
JOIN LATERAL (SELECT MAX(created_at) AS created_at FROM workflow_events
              WHERE batch_id = b.id AND to_status = 'CLOSED') done ON TRUE
WHERE done.created_at IS NOT NULL
GROUP BY m.name;
