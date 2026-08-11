-- =====================================================================
-- GREEN VALLEY DAIRY FARM — Demo Data Part 3
-- =====================================================================
-- Schema    : farm_impacgo
-- Admin ID  : 5f845652-eda2-4e6e-990c-6e729786e863
-- Run AFTER : demo_data_part1.sql AND demo_data_part2.sql
-- Covers    : All tables created by server migrations (new feature tables)
-- Safe      : Every INSERT uses ON CONFLICT DO NOTHING
-- =====================================================================

SET search_path TO farm_impacgo;

-- =====================================================================
-- 1. STAFF ATTENDANCE  (3 staff × 7 days = 21 rows)
--    Staff IDs from staff_users inserted in Part 1
-- =====================================================================
INSERT INTO staff_attendance
  (id, admin_id, staff_id, staff_name, attendance_date, status, check_in, check_out, notes)
VALUES
-- Ravi Kumar (admin)
('db000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-06-02','present','07:00','17:00',NULL),
('db000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-06-03','present','07:05','17:00',NULL),
('db000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-06-04','present','07:00','17:00',NULL),
('db000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-06-05','present','07:00','17:30','Mastitis emergency'),
('db000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-06-06','present','07:00','17:00',NULL),
('db000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-06-07','present','07:00','17:00',NULL),
('db000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-06-08','present','07:00',NULL,NULL),
-- Suresh Rao (milking operator)
('db000000-0000-0000-0000-000000000008','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-06-02','present','05:30','14:00',NULL),
('db000000-0000-0000-0000-000000000009','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-06-03','present','05:30','14:00',NULL),
('db000000-0000-0000-0000-000000000010','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-06-04','late','06:15','14:30','Delayed — transport issue'),
('db000000-0000-0000-0000-000000000011','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-06-05','present','05:30','14:00',NULL),
('db000000-0000-0000-0000-000000000012','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-06-06','present','05:30','14:00',NULL),
('db000000-0000-0000-0000-000000000013','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-06-07','present','05:30','14:00',NULL),
('db000000-0000-0000-0000-000000000014','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-06-08','present','05:30',NULL,NULL),
-- Anand Vet (vet tech)
('db000000-0000-0000-0000-000000000015','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-06-02','present','08:00','16:00',NULL),
('db000000-0000-0000-0000-000000000016','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-06-03','absent',NULL,NULL,'Personal leave'),
('db000000-0000-0000-0000-000000000017','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-06-04','present','08:00','16:00',NULL),
('db000000-0000-0000-0000-000000000018','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-06-05','present','08:00','18:00','Mastitis treatment support'),
('db000000-0000-0000-0000-000000000019','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-06-06','half_day','08:00','12:00','Medical appointment afternoon'),
('db000000-0000-0000-0000-000000000020','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-06-07','present','08:00','16:00',NULL),
('db000000-0000-0000-0000-000000000021','5f845652-eda2-4e6e-990c-6e729786e863','a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-06-08','present','08:00',NULL,NULL)
ON CONFLICT (admin_id, staff_id, attendance_date) DO NOTHING;

-- =====================================================================
-- 2. BULLS  (3 bulls)
-- =====================================================================
INSERT INTO bulls
  (id, admin_id, tag_number, name, breed, birth_date, purchase_date, is_active, notes)
VALUES
('cb000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'BULL-HF-41','Goliath','Holstein Friesian','2019-03-15','2021-06-01',true,
 'High-performance HF bull. EBV milk +850L. Used for natural service and AI straws.'),
('cb000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'BULL-JR-12','Jersey King','Jersey','2020-07-20','2022-01-10',true,
 'Pure Jersey bull. Excellent fat% genetics. Daughters consistently above 5% fat.'),
('cb000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'BULL-HF-38','Titan','Holstein Friesian','2018-11-08','2020-09-15',true,
 'Proven sire. 4th generation. Good conformation scores. Widely used for crossing.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 3. SEMEN INVENTORY  (4 batches)
-- =====================================================================
INSERT INTO semen_inventory
  (id, admin_id, bull_id, bull_name, breed, straw_count, supplier,
   batch_number, purchase_date, cost_per_straw, notes)
VALUES
('cc000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'cb000000-0000-0000-0000-000000000001','Goliath','Holstein Friesian',
 12,'Rajasthan Frozen Semen Bank','STR-HF-B122','2026-05-15',400.00,
 'Post-thaw motility 72%. Morphology 88%. Ready for use.'),
('cc000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'cb000000-0000-0000-0000-000000000001','Goliath','Holstein Friesian',
 8,'Rajasthan Frozen Semen Bank','STR-HF-B120','2026-03-10',400.00,
 'Previous batch. 2 straws used. 6 remaining.'),
('cc000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'cb000000-0000-0000-0000-000000000002','Jersey King','Jersey',
 10,'NDDB Frozen Semen','STR-JR-A225','2026-04-20',350.00,
 'Certified pure Jersey genetics. Imported straw. High conception rate.'),
('cc000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'cb000000-0000-0000-0000-000000000002','Jersey King','Jersey',
 15,'NDDB Frozen Semen','STR-JR-A220','2026-01-05',350.00,
 'Older batch — still within viability. Monitor conception closely.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 4. INSEMINATION LOG  (6 records)
-- =====================================================================
INSERT INTO insemination_log
  (id, admin_id, cow_tag, bull_id, semen_batch_id, insemination_date,
   method, technician_name, outcome, pregnancy_check_date, notes)
VALUES
('cd000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV007','cb000000-0000-0000-0000-000000000001','cc000000-0000-0000-0000-000000000002',
 '2025-08-20','ai','Dr. Suresh Babu','pregnant','2025-10-15',
 'First service. Successful conception. Calved 2026-05-19.'),
('cd000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV005','cb000000-0000-0000-0000-000000000002','cc000000-0000-0000-0000-000000000003',
 '2025-11-21','ai','Dr. Suresh Babu','pregnant','2026-01-15',
 'Jersey × Jersey. Confirmed in calf. Expected calving Aug 2026.'),
('cd000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV013','cb000000-0000-0000-0000-000000000002','cc000000-0000-0000-0000-000000000004',
 '2025-09-22','ai','Dr. Suresh Babu','pregnant','2025-11-20',
 'Virgin heifer first service. Confirmed. Calving due July 2026.'),
('cd000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV008','cb000000-0000-0000-0000-000000000001','cc000000-0000-0000-0000-000000000001',
 '2026-05-16','ai','Dr. Suresh Babu','negative','2026-06-01',
 '2nd service after GnRH treatment. Preg check negative. CIDR protocol planned.'),
('cd000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV014','cb000000-0000-0000-0000-000000000001','cc000000-0000-0000-0000-000000000001',
 '2026-06-02','ai','Dr. Suresh Babu','pending','2026-06-23',
 'Post heat detection on 2026-06-01. Pregnancy check due 2026-06-23.'),
('cd000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV015','cb000000-0000-0000-0000-000000000003','cc000000-0000-0000-0000-000000000002',
 '2026-05-21','ai','Dr. Suresh Babu','negative','2026-06-05',
 'First service as open cow. Preg check negative 2026-06-05.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 5. HEAT DETECTION LOG  (6 records)
-- =====================================================================
INSERT INTO heat_detection_log
  (id, admin_id, cow_tag, observation_date, observation_time, heat_signs,
   intensity, observed_by, action_taken, insemination_id, notes)
VALUES
('ce000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV007','2025-08-19','05:30','Standing heat, mucus discharge, restlessness',
 'strong','Suresh Rao','ai_scheduled',
 'cd000000-0000-0000-0000-000000000001','Observed during morning milking. AI next day.'),
('ce000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV005','2025-11-20','06:00','Restlessness, mucus discharge',
 'moderate','Ravi Kumar','ai_scheduled',
 'cd000000-0000-0000-0000-000000000002','Mild heat signs. AI performed following day.'),
('ce000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV008','2026-05-15','05:45','Standing heat, tail raising, bellowing',
 'moderate','Suresh Rao','ai_scheduled',
 'cd000000-0000-0000-0000-000000000004','Post GnRH treatment. Good response.'),
('ce000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV014','2026-06-01','05:30','Strong standing heat, clear discharge, bellowing',
 'strong','Suresh Rao','ai_scheduled',
 'cd000000-0000-0000-0000-000000000005','Excellent heat expression. AI day +1.'),
('ce000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV015','2026-05-20','06:00','Restlessness, mild standing heat',
 'mild','Ravi Kumar','ai_scheduled',
 'cd000000-0000-0000-0000-000000000006','Subtle heat signs detected by herdsman.'),
('ce000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV008','2026-03-10','05:00','Restlessness, mounting attempts',
 'mild','Suresh Rao','ai_performed',NULL,
 'First heat post-calving. AI performed. Subsequent preg check negative — earlier record.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 6. CALVING RECORDS  (matches calvings in existing data)
-- =====================================================================
INSERT INTO calving_records
  (id, admin_id, cow_tag, calving_date, calf_tag, calf_sex,
   birth_weight_kg, calving_ease, calf_alive, colostrum_given,
   complications, notes)
VALUES
('cf000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV001','2026-05-04','CA001','Female',32.0,'easy',true,true,
 NULL,'Milk fever treated within 4 hours of calving. Cow recovered fully.'),
('cf000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV003','2026-04-14','CA002','Male',30.0,'easy',true,true,
 NULL,'Uncomplicated. Bull calf — sale decision pending.'),
('cf000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV007','2026-05-19','CA003','Female',29.0,'easy',true,true,
 NULL,'First calving. Good maternal instinct. Calf needed bottle top-up 2.5L.'),
('cf000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV009','2026-03-30','CA004','Male',22.0,'easy',true,true,
 NULL,'Small Jersey male. Healthy. Weaned 2026-05-30.'),
('cf000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV010','2026-05-24','CA005','Female',33.0,'easy',true,true,
 NULL,'Large HF heifer calf. Excellent vigour at birth.'),
('cf000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV012','2026-03-10','CA006','Female',31.0,'easy',true,true,
 NULL,'5th calving for Priya. Seamless delivery. Heifer calf with strong genetics.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 7. DRY COW LOG  (3 records)
-- =====================================================================
INSERT INTO dry_cow_log
  (id, admin_id, cow_tag, dry_off_date, expected_calving_date,
   actual_calving_date, notes)
VALUES
('da000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV006','2026-04-10','2026-10-10',NULL,
 'Dried off at end of first lactation. Teat sealant applied. On dry cow ration.'),
('da000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV004','2025-12-12','2026-07-15',NULL,
 'Dried off 2 months post-pregnancy confirmation. Moving to close-up ration June.'),
('da000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV005','2026-02-01','2026-08-20',NULL,
 'Dried off on schedule. Udder health check clear. Transition feeding in progress.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 8. MASTITIS RECORDS  (2 records)
-- =====================================================================
INSERT INTO mastitis_records
  (id, admin_id, cow_tag, detection_date, affected_quarters,
   detection_method, severity, treatment, resolved_date, status, notes)
VALUES
('dc000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV011','2026-06-04','Right Rear',
 'clinical_signs','moderate',
 'Enrofloxacin 5% IM — 5-day course from 2026-06-05. Milk withheld from tank.',
 NULL,'active',
 'CMT grade 3+. Quarter hot, swollen, painful. Cow off feed. Temp 39.8°C. Withdrawal ends 2026-06-12.'),
('dc000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV001','2025-11-20','Left Front',
 'SCC','mild',
 'Intramammary tube (Mastione) × 3 days. Dry cow therapy at dry-off.',
 '2025-11-28','resolved',
 'SCC elevated to 450k. CMT grade 2 in LF. Responded well to intramammary treatment. Resolved before dry-off.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 9. PREGNANCY SCANS  (3 records)
-- =====================================================================
INSERT INTO pregnancy_scans
  (id, admin_id, cow_tag, scan_date, result, days_pregnant,
   expected_calving, scanned_by, method, notes)
VALUES
('dd000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV004','2025-12-10','positive',55,'2026-07-15',
 'Dr. Narasimha Rao','rectal_palpation',
 'Pregnancy confirmed at 55 days in calf. Good foetal development. Expected calving July 2026.'),
('dd000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV005','2026-01-15','positive',55,'2026-08-20',
 'Dr. Narasimha Rao','ultrasound',
 'Confirmed by ultrasound scan. Healthy foetus visible. Due August 2026.'),
('dd000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'GV013','2025-11-20','positive',59,'2026-07-01',
 'Dr. Narasimha Rao','ultrasound',
 'Confirmed in calf 59 days. First calf. Heifer now in Calving Pen — check daily.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 10. COW SCC RECORDS  (individual monthly SCC test results)
-- =====================================================================
INSERT INTO cow_scc_records
  (id, admin_id, cow_tag, test_date, scc_value, quarter,
   test_method, notes)
VALUES
('de000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','GV001','2026-06-05',185000,NULL,'lab','Monthly composite sample. Within normal range.'),
('de000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','GV002','2026-06-05',152000,NULL,'lab','Excellent SCC. Below 200k threshold.'),
('de000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','GV003','2026-06-05',170000,NULL,'lab','Good SCC. Monitoring.'),
('de000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','GV007','2026-06-05',215000,NULL,'lab','Slightly elevated. Monitor next month. No clinical signs.'),
('de000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','GV009','2026-06-05',162000,NULL,'lab','Good result for Jersey breed.'),
('de000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','GV010','2026-06-05',192000,NULL,'lab','Within range. Early lactation cow.'),
('de000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','GV011','2026-06-05',680000,'Right Rear','CMT','CRITICAL — Active mastitis quarter. Milk withheld.'),
('de000000-0000-0000-0000-000000000008','5f845652-eda2-4e6e-990c-6e729786e863','GV012','2026-06-05',178000,NULL,'lab','Veteran cow maintaining excellent udder health.'),
('de000000-0000-0000-0000-000000000009','5f845652-eda2-4e6e-990c-6e729786e863','GV014','2026-06-05',196000,NULL,'lab','Normal. Recently inseminated cow.'),
('de000000-0000-0000-0000-000000000010','5f845652-eda2-4e6e-990c-6e729786e863','GV011','2026-05-20',290000,NULL,'lab','WARNING — elevated SCC 1 month before mastitis outbreak. Should have flagged.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 11. EQUIPMENT ITEMS  (5 items)
-- =====================================================================
INSERT INTO equipment_items
  (id, admin_id, name, category, purchase_date,
   last_service_date, next_service_date, status, notes)
VALUES
('df000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'Milking Machine Unit 1','Milking Equipment','2022-03-15',
 '2026-03-01','2026-09-01','operational',
 'DeLaval 4-unit milking machine. Service every 6 months. Vacuum pump checked monthly.'),
('df000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'Bulk Milk Cooling Tank','Milk Storage','2021-08-20',
 '2026-01-15','2026-07-15','operational',
 '2000L direct expansion cooling tank. Temperature maintained at 4°C. Glycol levels OK.'),
('df000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'Tractor (Mahindra 475)','Farm Machinery','2020-06-10',
 '2026-04-20','2026-10-20','operational',
 '47HP tractor. Used for feed distribution and field work. Oil changed April 2026.'),
('df000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'Feed Mixer Wagon (1000L)','Feed Equipment','2023-01-05',
 '2026-02-10','2026-08-10','operational',
 'TMR mixer for total mixed ration. Auger and blades inspected. No wear issues.'),
('df000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 'Water Pump (3HP)','Water System','2019-11-30',
 '2026-05-01','2026-11-01','needs_service',
 'Borewell submersible pump. Pressure slightly reduced. Service due before summer peak.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 12. MAINTENANCE LOG  (5 records)
-- =====================================================================
INSERT INTO maintenance_log
  (id, admin_id, equipment_id, maintenance_date, type,
   description, cost, performed_by, next_due_date, notes)
VALUES
('e0000000-0000-0000-0001-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'df000000-0000-0000-0000-000000000001','2026-03-01','routine',
 'Milking machine 6-month service. Replace liners, check vacuum, clean pulsators.',
 2800.00,'Srinivas Equipment Services','2026-09-01',
 'All 4 units serviced. New liners fitted. Vacuum level: 44 kPa. Good condition.'),
('e0000000-0000-0000-0001-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'df000000-0000-0000-0000-000000000002','2026-01-15','routine',
 'Bulk tank service. Clean evaporator, check refrigerant, test thermostat.',
 1500.00,'ColdTech Refrigeration','2026-07-15',
 'Glycol level topped up. Thermostat calibrated. Cooling performance optimal.'),
('e0000000-0000-0000-0001-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'df000000-0000-0000-0000-000000000003','2026-04-20','routine',
 'Tractor oil change, air filter, fuel filter. Tyre pressure check.',
 650.00,'Mahindra Service Centre','2026-10-20',
 'Engine oil 15W40 changed. Air filter cleaned. All tyres at 30 PSI.'),
('e0000000-0000-0000-0001-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'df000000-0000-0000-0000-000000000004','2026-02-10','routine',
 'Feed mixer auger inspection, gearbox oil, belt tension check.',
 800.00,'Ravi Kumar','2026-08-10',
 'No wear on auger. Belt tension correct. Gearbox oil changed.'),
('e0000000-0000-0000-0001-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 'df000000-0000-0000-0000-000000000005','2026-05-01','repair',
 'Water pump pressure check. Impeller worn — partial repair done.',
 1200.00,'Bharat Pumps & Motors','2026-11-01',
 'Impeller replaced. Pressure restored to 80%. Full replacement recommended within 6 months.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 13. WATER READINGS  (7 days of tank readings)
-- =====================================================================
INSERT INTO water_readings
  (id, admin_id, reading_date, source_name, volume_liters,
   ph_level, temperature_c, quality_status, notes)
VALUES
('e1000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-01','Main Borewell',4800.00,7.2,28.5,'good','Normal daily consumption. All animals watered.'),
('e1000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-02','Main Borewell',4950.00,7.1,28.8,'good','Slight increase — hot day, higher consumption.'),
('e1000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-03','Main Borewell',4750.00,7.3,27.9,'good','Normal range.'),
('e1000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-04','Main Borewell',5100.00,7.2,29.2,'good','Heat stress day — increased water intake.'),
('e1000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-05','Main Borewell',4800.00,7.1,28.5,'good','Normal.'),
('e1000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-06','Main Borewell',4900.00,7.4,28.0,'good','pH slightly high — check softener.'),
('e1000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-07','Main Borewell',4850.00,7.2,28.3,'good','Normal. Weekly test also done — all parameters pass.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 14. PAYROLL RECORDS  (3 staff for June 2026)
-- =====================================================================
INSERT INTO payroll_records
  (id, admin_id, staff_id, staff_name, pay_month,
   monthly_salary, days_present, days_absent,
   overtime_hours, overtime_rate, deductions, net_pay,
   paid_date, notes)
VALUES
('e2000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'a1000000-0000-0000-0000-000000000001','Ravi Kumar','2026-05',
 35000.00,26,0,8,150.00,0.00,36200.00,'2026-05-31',
 'May 2026 payroll. 8 overtime hours during calving season.'),
('e2000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'a1000000-0000-0000-0000-000000000002','Suresh Rao','2026-05',
 22000.00,25,1,0,0.00,733.33,21266.67,'2026-05-31',
 'May 2026. 1 absent day deducted. No overtime.'),
('e2000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'a1000000-0000-0000-0000-000000000003','Anand Kumar','2026-05',
 28000.00,24,2,4,150.00,1866.67,26733.33,'2026-05-31',
 'May 2026. 2 absent days. 4 overtime hours for vaccination day.')
ON CONFLICT (admin_id, staff_id, pay_month) DO NOTHING;

-- =====================================================================
-- 15. RATION RECIPES  (2 TMR rations)
-- =====================================================================
INSERT INTO ration_recipes
  (id, admin_id, name, target_group, dm_kg, notes)
VALUES
('e3000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'Lactating Cow TMR','milking',22.5,
 'High-energy TMR for peak lactation cows. Target 20+ L/day. Balanced for 18% CP, 68% TDN.'),
('e3000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'Dry Cow Close-Up Ration','dry',14.0,
 'Transition ration for close-up dry cows (last 3 weeks before calving). Low potassium, DCAD -100.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 16. RATION INGREDIENTS
-- =====================================================================
INSERT INTO ration_ingredients
  (id, recipe_id, ingredient_name, quantity_kg, dm_pct, cost_per_kg)
VALUES
-- Lactating cow TMR
('e4000000-0000-0000-0000-000000000001','e3000000-0000-0000-0000-000000000001','Maize Silage',15.0,35.0,4.50),
('e4000000-0000-0000-0000-000000000002','e3000000-0000-0000-0000-000000000001','Cattle Concentrate',6.0,88.0,18.50),
('e4000000-0000-0000-0000-000000000003','e3000000-0000-0000-0000-000000000001','Hay / Dry Grass',4.0,86.0,6.00),
('e4000000-0000-0000-0000-000000000004','e3000000-0000-0000-0000-000000000001','Mineral Mixture',0.15,98.0,85.00),
('e4000000-0000-0000-0000-000000000005','e3000000-0000-0000-0000-000000000001','Common Salt',0.05,99.0,12.00),
-- Dry cow ration
('e4000000-0000-0000-0000-000000000006','e3000000-0000-0000-0000-000000000002','Hay / Dry Grass',8.0,86.0,6.00),
('e4000000-0000-0000-0000-000000000007','e3000000-0000-0000-0000-000000000002','Maize Silage',5.0,35.0,4.50),
('e4000000-0000-0000-0000-000000000008','e3000000-0000-0000-0000-000000000002','Cattle Concentrate',1.5,88.0,18.50)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 17. PASTURE COVERS  (4 paddocks × 2 readings)
-- =====================================================================
INSERT INTO pasture_covers
  (id, admin_id, paddock_name, cover_date, kg_dm_ha, area_ha, notes)
VALUES
('e5000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','North Paddock','2026-06-01',2850.0,5.5,'Good cover. Pre-grazing. Ryegrass dominant.'),
('e5000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','South Paddock','2026-06-01',2200.0,4.8,'Moderate cover. 3 days post-grazing recovery.'),
('e5000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','East Paddock','2026-06-01',3100.0,3.2,'High cover — ready to graze. Move cows here from North.'),
('e5000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','West Paddock','2026-06-01',1800.0,3.5,'Low cover — resting. Fertiliser applied 2026-05-28.'),
('e5000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','North Paddock','2026-06-07',1600.0,5.5,'Post-grazing residual. Needs 7 days rest minimum.'),
('e5000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','East Paddock','2026-06-07',1750.0,3.2,'Post-grazing residual. Good utilisation.'),
('e5000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','South Paddock','2026-06-07',2900.0,4.8,'Recovered well. Ready to graze again.'),
('e5000000-0000-0000-0000-000000000008','5f845652-eda2-4e6e-990c-6e729786e863','West Paddock','2026-06-07',2100.0,3.5,'Good recovery after fertiliser. Pre-grazing in 3 days.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 18. SUPPLEMENT LOGS  (5 records)
-- =====================================================================
INSERT INTO supplement_logs
  (id, admin_id, supplement_type, log_date, quantity_kg, cost, notes)
VALUES
('e6000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'Mineral Mixture','2026-06-01',1.20,102.00,'Daily mineral allocation for Milking Shed A (8 cows × 150g).'),
('e6000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'Calcium Borogluconate','2026-05-04',0.40,38.00,'Post-calving supplement for GV001. Milk fever prevention protocol.'),
('e6000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'Vitamin AD3E','2026-04-15',0.08,10.40,'Vaccination day supplement. All 15 cows received vitamin injection.'),
('e6000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'Yeast Culture (Saccharomyces)','2026-06-01',0.30,135.00,'New feed additive trial. Added to lactating cow TMR for rumen buffer effect.'),
('e6000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 'Bypass Fat (Megalac)','2026-06-01',0.50,87.50,'Energy supplement for peak lactation cows (top 4 producers).')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 19. FINANCE TRANSACTIONS  (15 records — income & expenses)
-- =====================================================================
INSERT INTO finance_transactions
  (id, admin_id, transaction_date, type, category, amount,
   description, source_type, source_id, is_auto)
VALUES
-- INCOME — Milk sales (weekly)
('e7000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-07','income','milk_sales',5366.40,'Milk sales week ending 2026-06-07. 141.2L × ₹38/L','milk',NULL,false),
('e7000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','2026-05-31','income','milk_sales',5124.20,'Milk sales week ending 2026-05-31. 134.8L × ₹38/L','milk',NULL,false),
('e7000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','2026-05-24','income','milk_sales',5078.00,'Milk sales week ending 2026-05-24. 133.6L × ₹38/L','milk',NULL,false),
-- EXPENSES — Feed
('e7000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-01','expense','feed',9250.00,'Monthly concentrate delivery — 500kg × ₹18.50','inventory',NULL,false),
('e7000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-01','expense','feed',6000.00,'Hay delivery — 1000kg × ₹6.00','inventory',NULL,false),
('e7000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-01','expense','feed',9000.00,'Maize silage — 2000kg × ₹4.50','inventory',NULL,false),
-- EXPENSES — Vet & Medicine
('e7000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-05','expense','vet_medicine',1800.00,'Vet visit — Dr. Narasimha Rao (mastitis + repro consult)','vet_visit',NULL,false),
('e7000000-0000-0000-0000-000000000008','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-05','expense','vet_medicine',1100.00,'Enrofloxacin injection course — GV011 mastitis treatment','treatment',NULL,false),
('e7000000-0000-0000-0000-000000000009','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-03','expense','vet_medicine',600.00,'AI service — Dr. Suresh Babu (GV014 insemination)','vet_visit',NULL,false),
('e7000000-0000-0000-0000-000000000010','5f845652-eda2-4e6e-990c-6e729786e863','2026-04-15','expense','vet_medicine',2800.00,'Annual BQ + HS vaccination — all 15 cows','vaccination',NULL,false),
-- EXPENSES — Labour
('e7000000-0000-0000-0000-000000000011','5f845652-eda2-4e6e-990c-6e729786e863','2026-05-31','expense','labour',84200.00,'May 2026 staff payroll — Ravi, Suresh, Anand (3 staff)','payroll',NULL,false),
-- EXPENSES — Maintenance
('e7000000-0000-0000-0000-000000000012','5f845652-eda2-4e6e-990c-6e729786e863','2026-03-01','expense','maintenance',2800.00,'Milking machine 6-month service — Srinivas Equipment','maintenance',NULL,false),
('e7000000-0000-0000-0000-000000000013','5f845652-eda2-4e6e-990c-6e729786e863','2026-05-01','expense','maintenance',1200.00,'Water pump repair — Bharat Pumps & Motors','maintenance',NULL,false),
-- INCOME — Calf sale
('e7000000-0000-0000-0000-000000000014','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-05','income','calf_sale',18000.00,'Bull calf CA002 (HF×Jersey, 55 days, 58kg) sold to local dairy','calf',NULL,false),
-- EXPENSES — Utilities
('e7000000-0000-0000-0000-000000000015','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-01','expense','utilities',4500.00,'June electricity bill — milking parlour + cold storage','utility',NULL,false)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 20. MILK INCOME RECORDS  (7 days)
-- =====================================================================
INSERT INTO milk_income_records
  (id, admin_id, income_date, volume_liters, price_per_liter,
   total_amount, buyer, notes)
VALUES
('e8000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-01',138.1,38.00,5247.80,'Visakha Dairy Co-op','Morning + evening combined'),
('e8000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-02',141.8,38.00,5388.40,'Visakha Dairy Co-op','Good yield day'),
('e8000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-03',135.6,38.00,5152.80,'Visakha Dairy Co-op','Slight drop — heat stress'),
('e8000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-04',138.8,38.00,5274.40,'Visakha Dairy Co-op','GV011 milk withheld — mastitis'),
('e8000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-05',140.2,38.00,5327.60,'Visakha Dairy Co-op','Normal collection'),
('e8000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-06',139.5,38.00,5301.00,'Visakha Dairy Co-op','Normal collection'),
('e8000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','2026-06-07',141.2,38.00,5365.60,'Visakha Dairy Co-op','Best day this week')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 21. FARM TASKS  (5 tasks — mix of pending, completed, overdue)
-- =====================================================================
INSERT INTO farm_tasks
  (id, admin_id, title, description, due_date, priority,
   status, assigned_to, category, is_overdue)
VALUES
('e9000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'FMD Vaccination — Entire Herd',
 'Schedule and administer FMD biannual vaccination for all 15 cows and eligible calves. Contact Dr. Narasimha Rao to confirm date.',
 '2026-06-20','high','pending','Ravi Kumar','health',false),
('e9000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'Pregnancy Check — GV014 Rekha',
 'AI performed 2026-06-02. Pregnancy check due 21 days post-service. Schedule rectal palpation with vet.',
 '2026-06-23','medium','pending','Ravi Kumar','reproduction',false),
('e9000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'Mastitis Follow-up — GV011 Anitha',
 'Re-examine RR quarter on 2026-06-12. If SCC still elevated send milk for culture & sensitivity. Check withdrawal period end date.',
 '2026-06-12','high','pending','Anand Kumar','health',false),
('e9000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 'Monitor GV013 Suma — Pre-Calving',
 'First-time calver due ~2026-07-01. Check daily for signs of imminent calving: udder filling, relaxation of pelvic ligaments, restlessness.',
 '2026-07-01','high','pending','Suresh Rao','herd',false),
('e9000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 'CIDR Protocol — GV008 Radha',
 'Cow has had 2 failed AI services. Discuss CIDR + PGF2α synchronisation protocol with Dr. Narasimha Rao. BCS improvement target 3.0+.',
 '2026-06-10','medium','pending','Ravi Kumar','reproduction',false)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 22. MOVEMENT REGISTER  (5 formal movement records)
-- =====================================================================
INSERT INTO movement_register
  (id, admin_id, movement_date, animal_tag, animal_type,
   from_location, to_location, reason, transport_details, notes)
VALUES
('ea000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 '2026-06-04','GV011','cow',
 'Milking Shed A','Sick Bay',
 'Disease isolation — acute mastitis',
 'Moved on foot within farm',
 'Isolated to prevent cross-contamination. Milk withheld from bulk tank. Record in vet register.'),
('ea000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 '2026-06-01','GV013','cow',
 'Dry Cow Block','Calving Pen',
 'Pre-calving close-up — 30 days before expected calving',
 'Moved on foot within farm',
 'First-time heifer. Daily observation required. Calving expected ~2026-07-01.'),
('ea000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 '2026-06-05','CA002','calf',
 'Heifer Block','Off Farm — Buyer',
 'Sale — bull calf',
 'Transported by buyer vehicle (AP 05 CD 7823)',
 'Sold to Sri Venkata Dairy. Weight at sale 58kg. Health cert issued. Movement cert #GV-2026-0605-01.'),
('ea000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 '2026-05-30','CA004','calf',
 'Calving Pen','Heifer Block',
 'Post-weaning group transfer',
 'Moved on foot within farm',
 'Weaned at 61 days. Moved to group pen with CA002 and CA006.'),
('ea000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 '2026-04-10','GV006','cow',
 'Milking Shed A','Dry Cow Block',
 'Dry-off — end of lactation',
 'Moved on foot within farm',
 'Teat sealant applied by Dr. Anand Kumar. Dried off after 305 days in milk. Moved to dry cow ration.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- VERIFICATION QUERY (uncomment to check counts)
-- =====================================================================
-- SELECT 'staff_attendance'    , count(*) FROM staff_attendance    UNION ALL
-- SELECT 'bulls'               , count(*) FROM bulls               UNION ALL
-- SELECT 'semen_inventory'     , count(*) FROM semen_inventory     UNION ALL
-- SELECT 'insemination_log'    , count(*) FROM insemination_log    UNION ALL
-- SELECT 'heat_detection_log'  , count(*) FROM heat_detection_log  UNION ALL
-- SELECT 'calving_records'     , count(*) FROM calving_records     UNION ALL
-- SELECT 'dry_cow_log'         , count(*) FROM dry_cow_log         UNION ALL
-- SELECT 'mastitis_records'    , count(*) FROM mastitis_records    UNION ALL
-- SELECT 'pregnancy_scans'     , count(*) FROM pregnancy_scans     UNION ALL
-- SELECT 'cow_scc_records'     , count(*) FROM cow_scc_records     UNION ALL
-- SELECT 'equipment_items'     , count(*) FROM equipment_items     UNION ALL
-- SELECT 'maintenance_log'     , count(*) FROM maintenance_log     UNION ALL
-- SELECT 'water_readings'      , count(*) FROM water_readings      UNION ALL
-- SELECT 'payroll_records'     , count(*) FROM payroll_records     UNION ALL
-- SELECT 'ration_recipes'      , count(*) FROM ration_recipes      UNION ALL
-- SELECT 'ration_ingredients'  , count(*) FROM ration_ingredients  UNION ALL
-- SELECT 'pasture_covers'      , count(*) FROM pasture_covers      UNION ALL
-- SELECT 'supplement_logs'     , count(*) FROM supplement_logs     UNION ALL
-- SELECT 'finance_transactions', count(*) FROM finance_transactions UNION ALL
-- SELECT 'milk_income_records' , count(*) FROM milk_income_records UNION ALL
-- SELECT 'farm_tasks'          , count(*) FROM farm_tasks          UNION ALL
-- SELECT 'movement_register'   , count(*) FROM movement_register;
