-- =====================================================================
-- GREEN VALLEY DAIRY FARM — Demo Data  (Part 2 of 2)
-- =====================================================================
-- Schema    : farm_impacgo
-- Admin ID  : 5f845652-eda2-4e6e-990c-6e729786e863
-- Run AFTER : demo_data_part1.sql
-- =====================================================================

SET search_path TO farm_impacgo;

-- =====================================================================
-- 13. BCS RECORDS  (2 scores per cow over past 6 weeks)
-- =====================================================================
INSERT INTO bcs_records
  (id, admin_id, cow_id, score_date, bcs_score, lameness_score, hygiene_score, scorer_name, notes)
VALUES
-- GV001 Lakshmi
('bc000000-0000-0000-0001-000000000101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001','2026-04-28 08:00:00+05:30',3.0,1,2,'Ravi Kumar','Post-calving BCS. Target maintain 3.0 through peak.'),
('bc000000-0000-0000-0001-000000000102','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001','2026-05-26 08:00:00+05:30',3.0,1,2,'Ravi Kumar','Holding BCS well. Milk yield steady.'),
-- GV002 Kamala
('bc000000-0000-0000-0002-000000000201','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000002','2026-04-28 08:00:00+05:30',3.5,1,2,'Ravi Kumar','Good BCS. Jersey — watch for over-conditioning.'),
('bc000000-0000-0000-0002-000000000202','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000002','2026-05-26 08:00:00+05:30',3.5,1,2,'Ravi Kumar','BCS stable. Lactation mid-peak.'),
-- GV003 Savitri
('bc000000-0000-0000-0003-000000000301','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000003','2026-04-28 08:00:00+05:30',3.0,1,2,'Ravi Kumar','Slight BCS loss in early lactation — expected.'),
('bc000000-0000-0000-0003-000000000302','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000003','2026-05-26 08:00:00+05:30',3.0,1,2,'Ravi Kumar','Recovering BCS. High producer — monitor feed intake.'),
-- GV004 Durga (Pregnant)
('bc000000-0000-0000-0004-000000000401','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000004','2026-04-20 08:00:00+05:30',3.5,1,2,'Ravi Kumar','Good pre-calving BCS. Transition cow feeding started.'),
('bc000000-0000-0000-0004-000000000402','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000004','2026-05-20 08:00:00+05:30',3.5,1,2,'Ravi Kumar','Ideal BCS entering close-up dry period.'),
-- GV005 Parvati (Pregnant)
('bc000000-0000-0000-0005-000000000501','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000005','2026-04-20 08:00:00+05:30',3.5,1,2,'Ravi Kumar','BCS appropriate for stage of pregnancy.'),
('bc000000-0000-0000-0005-000000000502','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000005','2026-05-20 08:00:00+05:30',3.5,1,2,'Ravi Kumar','Maintaining well. No over-conditioning.'),
-- GV006 Meena (Dry)
('bc000000-0000-0000-0006-000000000601','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000006','2026-04-10 08:00:00+05:30',3.0,1,2,'Ravi Kumar','BCS at dry-off. Aim for 3.5 by calving.'),
('bc000000-0000-0000-0006-000000000602','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000006','2026-05-20 08:00:00+05:30',3.5,1,2,'Ravi Kumar','BCS improving on dry cow ration. On target.'),
-- GV007 Geetha
('bc000000-0000-0000-0007-000000000701','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000007','2026-05-20 08:00:00+05:30',3.0,1,2,'Ravi Kumar','First calving — normal BCS post-parturition.'),
('bc000000-0000-0000-0007-000000000702','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000007','2026-05-26 08:00:00+05:30',3.0,1,2,'Ravi Kumar','BCS maintained. Good recovery.'),
-- GV008 Radha (Open)
('bc000000-0000-0000-0008-000000000801','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008','2026-04-28 08:00:00+05:30',2.5,2,2,'Ravi Kumar','Low BCS — contributing to anoestrus? Improve nutrition.'),
('bc000000-0000-0000-0008-000000000802','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008','2026-05-26 08:00:00+05:30',2.5,2,2,'Ravi Kumar','BCS unchanged. Continue nutritional support. Vet involved.'),
-- GV011 Anitha (Sick)
('bc000000-0000-0000-0011-000001100101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000011','2026-05-20 08:00:00+05:30',2.5,2,3,'Dr. Anand Kumar','BCS dropped since mastitis onset. Udder hygiene poor.'),
('bc000000-0000-0000-0011-000001100102','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000011','2026-06-05 08:00:00+05:30',2.0,2,3,'Dr. Anand Kumar','BCS further declined during illness. Nutritional support required.'),
-- GV012 Priya
('bc000000-0000-0000-0012-000001200101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000012','2026-04-28 08:00:00+05:30',3.0,1,2,'Ravi Kumar','5th lactation veteran holding BCS well.'),
('bc000000-0000-0000-0012-000001200102','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000012','2026-05-26 08:00:00+05:30',3.0,1,2,'Ravi Kumar','Consistent BCS. Top producer maintaining condition.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 14. WEIGHT RECORDS
-- =====================================================================
INSERT INTO weight_records
  (id, admin_id, cow_id, calf_id, weigh_date, weight_kg, data_source, notes)
VALUES
-- Cows — weighed 2026-05-28
('a7000000-0000-0000-0001-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001',NULL,'2026-05-28 07:30:00+05:30',510.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000002',NULL,'2026-05-28 07:30:00+05:30',390.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000003',NULL,'2026-05-28 07:30:00+05:30',480.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000004',NULL,'2026-05-22 07:30:00+05:30',490.0,'manual','Dry cow block weigh'),
('a7000000-0000-0000-0001-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000005',NULL,'2026-05-22 07:30:00+05:30',400.0,'manual','Dry cow block weigh'),
('a7000000-0000-0000-0001-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000006',NULL,'2026-05-22 07:30:00+05:30',460.0,'manual','Dry cow block weigh'),
('a7000000-0000-0000-0001-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000007',NULL,'2026-05-28 07:30:00+05:30',440.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000008','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008',NULL,'2026-05-28 07:30:00+05:30',520.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000009','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000009',NULL,'2026-05-28 07:30:00+05:30',395.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000010','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000010',NULL,'2026-05-28 07:30:00+05:30',500.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000011','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000011',NULL,'2026-06-05 07:30:00+05:30',435.0,'manual','Weight on admission to sick bay'),
('a7000000-0000-0000-0001-000000000012','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000012',NULL,'2026-05-28 07:30:00+05:30',470.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000013','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000013',NULL,'2026-05-22 07:30:00+05:30',380.0,'manual','Close-up dry cow weigh'),
('a7000000-0000-0000-0001-000000000014','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000014',NULL,'2026-05-28 07:30:00+05:30',495.0,'manual','Monthly weigh day'),
('a7000000-0000-0000-0001-000000000015','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000015',NULL,'2026-05-28 07:30:00+05:30',425.0,'manual','Monthly weigh day'),
-- Calves — weighed 2026-06-05
('a7000000-0000-0000-0001-000000000016','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000001','2026-06-05 07:30:00+05:30',46.0,'manual','Fortnightly calf weigh'),
('a7000000-0000-0000-0001-000000000017','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000002','2026-06-05 07:30:00+05:30',58.0,'manual','Post-weaning weigh'),
('a7000000-0000-0000-0001-000000000018','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000003','2026-06-05 07:30:00+05:30',38.0,'manual','Fortnightly calf weigh — good recovery post navel ill'),
('a7000000-0000-0000-0001-000000000019','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000004','2026-06-05 07:30:00+05:30',56.0,'manual','Post-weaning weigh'),
('a7000000-0000-0000-0001-000000000020','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000005','2026-06-05 07:30:00+05:30',42.0,'manual','Fortnightly calf weigh'),
('a7000000-0000-0000-0001-000000000021','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000006','2026-06-05 07:30:00+05:30',72.0,'manual','90-day weigh. ADG 0.46 kg/day — excellent.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 15. REPRODUCTION RECORDS
-- =====================================================================
INSERT INTO reproduction_records
  (id, admin_id, cow_id, record_type, event_date,
   bull_code, semen_batch, technician, service_number, straw_cost,
   preg_method, preg_result, preg_days, calving_ease,
   calf_id, calf_sex, calf_alive, heat_intensity, heat_signs, notes)
VALUES
-- GV001 Lakshmi — natural service + calving
('a8000000-0000-0000-0001-000000000101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001','natural_service','2025-08-15 00:00:00+05:30',
 'BULL-HF-41',NULL,'Ravi Kumar',1,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,3,ARRAY['standing heat','mucus discharge'],'Observed standing heat AM. Natural service bull pen.'),
('a8000000-0000-0000-0001-000000000102','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001','pregnancy_check','2025-10-20 00:00:00+05:30',
 NULL,NULL,'Dr. Narasimha Rao',NULL,NULL,'rectal_palpation','positive',66,NULL,NULL,NULL,NULL,NULL,NULL,'Pregnancy confirmed. 66 days in calf.'),
('a8000000-0000-0000-0001-000000000103','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001','calving','2026-05-04 04:30:00+05:30',
 NULL,NULL,'Ravi Kumar',NULL,NULL,NULL,NULL,NULL,1,'e0000000-0000-0000-0000-000000000001','Female',true,NULL,NULL,'Easy calving. Heifer calf. Milk fever treated within 4 hours.'),

-- GV003 Savitri — natural service + calving
('a8000000-0000-0000-0003-000000000301','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000003','natural_service','2025-07-10 00:00:00+05:30',
 'BULL-HF-38',NULL,'Ravi Kumar',1,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,2,ARRAY['standing heat','restlessness'],'Morning observation.'),
('a8000000-0000-0000-0003-000000000302','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000003','calving','2026-04-14 03:15:00+05:30',
 NULL,NULL,'Suresh Rao',NULL,NULL,NULL,NULL,NULL,1,'e0000000-0000-0000-0000-000000000002','Male',true,NULL,NULL,'Uncomplicated calving. Bull calf — consider early sale.'),

-- GV004 Durga — AI service + pregnancy confirmed
('a8000000-0000-0000-0004-000000000401','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000004','heat','2025-10-10 00:00:00+05:30',
 NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,3,ARRAY['standing heat','swollen vulva','clear discharge'],'Strong heat signs observed.'),
('a8000000-0000-0000-0004-000000000402','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000004','natural_service','2025-10-16 00:00:00+05:30',
 'BULL-HF-41',NULL,'Ravi Kumar',1,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'Second heat cycle after calving — natural service.'),
('a8000000-0000-0000-0004-000000000403','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000004','pregnancy_check','2025-12-10 00:00:00+05:30',
 NULL,NULL,'Dr. Narasimha Rao',NULL,NULL,'rectal_palpation','positive',55,NULL,NULL,NULL,NULL,NULL,NULL,'Confirmed. Expected calving 2026-07-15.'),

-- GV005 Parvati — AI + pregnancy confirmed
('a8000000-0000-0000-0005-000000000501','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000005','heat','2025-11-15 00:00:00+05:30',
 NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,2,ARRAY['restlessness','mucus discharge'],'Mild heat signs observed.'),
('a8000000-0000-0000-0005-000000000502','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000005','ai_service','2025-11-21 00:00:00+05:30',
 NULL,'STR-JR-A220','Dr. Suresh Babu (AI Tech)',1,350.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'Jersey semen. Synchronised AI programme.'),
('a8000000-0000-0000-0005-000000000503','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000005','pregnancy_check','2026-01-15 00:00:00+05:30',
 NULL,NULL,'Dr. Narasimha Rao',NULL,NULL,'ultrasound','positive',55,NULL,NULL,NULL,NULL,NULL,NULL,'Confirmed by ultrasound. Expected calving 2026-08-20.'),

-- GV007 Geetha — AI + calving
('a8000000-0000-0000-0007-000000000701','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000007','ai_service','2025-08-20 00:00:00+05:30',
 NULL,'STR-HF-B115','Dr. Suresh Babu (AI Tech)',1,400.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'First service for this heifer.'),
('a8000000-0000-0000-0007-000000000702','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000007','calving','2026-05-19 05:00:00+05:30',
 NULL,NULL,'Ravi Kumar',NULL,NULL,NULL,NULL,NULL,1,'e0000000-0000-0000-0000-000000000003','Female',true,NULL,NULL,'First calving. Uncomplicated. Good maternal instinct.'),

-- GV008 Radha — heat + AI + negative preg check
('a8000000-0000-0000-0008-000000000801','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008','heat','2026-05-15 00:00:00+05:30',
 NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,2,ARRAY['restlessness','tail raising'],'Heat detected after GnRH treatment.'),
('a8000000-0000-0000-0008-000000000802','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008','ai_service','2026-05-16 00:00:00+05:30',
 NULL,'STR-HF-B120','Dr. Suresh Babu (AI Tech)',2,400.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2nd service. Previous service 2026-03-10 was negative.'),
('a8000000-0000-0000-0008-000000000803','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008','pregnancy_check','2026-06-01 00:00:00+05:30',
 NULL,NULL,'Dr. Narasimha Rao',NULL,NULL,'rectal_palpation','negative',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'Not in calf. CIDR + GnRH protocol recommended.'),

-- GV013 Suma — AI + pregnancy confirmed (imminent calving)
('a8000000-0000-0000-0013-000001300101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000013','ai_service','2025-09-22 00:00:00+05:30',
 NULL,'STR-JR-A225','Dr. Suresh Babu (AI Tech)',1,350.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'First service — virgin heifer.'),
('a8000000-0000-0000-0013-000001300102','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000013','pregnancy_check','2025-11-20 00:00:00+05:30',
 NULL,NULL,'Dr. Narasimha Rao',NULL,NULL,'ultrasound','positive',59,NULL,NULL,NULL,NULL,NULL,NULL,'Confirmed in calf. Expected calving ~2026-07-01. Watch closely from June.'),

-- GV014 Rekha — heat + AI (fresh service, check pending)
('a8000000-0000-0000-0014-000001400101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000014','heat','2026-06-01 00:00:00+05:30',
 NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,3,ARRAY['standing heat','clear discharge','bellowing'],'Strong heat signs. Excellent candidate for AI.'),
('a8000000-0000-0000-0014-000001400102','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000014','ai_service','2026-06-02 00:00:00+05:30',
 NULL,'STR-HF-B122','Dr. Suresh Babu (AI Tech)',1,400.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,'AI performed. Pregnancy check scheduled 2026-06-23.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 16. TREATMENTS  (5 active/recent treatments)
-- =====================================================================
INSERT INTO treatments (
  id, admin_id, cow_id, calf_id, cow_tag, calf_tag,
  treatment_type, medication_name, diagnosis,
  dosage, administration_route, frequency, duration,
  treatment_date, treatment_time, requires_followup,
  next_treatment_date, followup_instructions,
  vet_name, batch_number, cost,
  withdrawal_days, withdrawal_ends_at,
  is_active, notes
) VALUES

-- T01 — GV011 Anitha — Mastitis
('a9000000-0000-0000-0000-000000000001',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000011', NULL, 'GV011', NULL,
 'Antibiotic', 'Enrofloxacin Injection 5% (Baytril)', 'Acute Mastitis — Right Rear Quarter',
 '5 mg/kg body weight (2.2 ml/kg)', 'Intramuscular', 'Once daily', '5 days',
 '2026-06-05', '08:00:00', true,
 '2026-06-12', 'Re-examine udder on 2026-06-12. If SCC still elevated, send milk sample for culture and sensitivity.',
 'Dr. Narasimha Rao', 'BT-ENR-2026-04', 1100.00,
 7, '2026-06-12',
 true, 'Milk withheld from tank. Quarter swollen and hot. CMT grade 3+ in RR quarter.'),

-- T02 — GV008 Radha — Anoestrus/Hormonal
('a9000000-0000-0000-0000-000000000002',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000008', NULL, 'GV008', NULL,
 'Hormonal', 'GnRH Injection (Receptal 10 mcg/ml)', 'Anoestrus — Suspected Ovarian Cyst',
 '2.5 ml (25 mcg GnRH)', 'Intramuscular', 'Single dose', 'One-off',
 '2026-05-25', '09:00:00', true,
 '2026-06-25', 'If still open after 2026-06-25, discuss CIDR protocol. Ensure BCS ≥ 3.0.',
 'Dr. Narasimha Rao', 'BT-GNR-2026-03', 450.00,
 0, NULL,
 true, 'GnRH given to stimulate ovulation. AI followed on 2026-05-16. Pregnancy check negative.'),

-- T03 — CA003 Bhavya — Navel Ill
('a9000000-0000-0000-0000-000000000003',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 NULL, 'e0000000-0000-0000-0000-000000000003', NULL, 'CA003',
 'Antibiotic', 'Oxytetracycline Long-Acting Injection', 'Omphalitis (Navel Ill)',
 '20 mg/kg body weight', 'Intramuscular', 'Every 48 hours', '3 treatments',
 '2026-05-22', '07:30:00', true,
 '2026-06-05', 'Check navel daily. Navel dry and clean by 2026-06-01. No further treatment needed.',
 'Dr. Anand Kumar', 'BT-OXY-2026-02', 380.00,
 14, '2026-06-05',
 false, 'Navel swollen and discharging at 3 days old. Responded well to treatment. Now fully recovered.'),

-- T04 — GV001 Lakshmi — Milk Fever (post-calving)
('a9000000-0000-0000-0000-000000000004',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000001', NULL, 'GV001', NULL,
 'Supportive', 'Calcium Borogluconate 20% IV Solution', 'Post-Calving Hypocalcaemia (Milk Fever)',
 '400 ml IV slow infusion', 'Intravenous', 'Single dose (repeated if needed)', 'One-off',
 '2026-05-04', '05:30:00', false,
 NULL, NULL,
 'Dr. Narasimha Rao', 'BT-CAL-2026-01', 350.00,
 0, NULL,
 false, 'Recumbent cow at calving. Rapid recovery after calcium IV. Up within 1 hour. No repeat needed.'),

-- T05 — GV014 Rekha — Foot Rot
('a9000000-0000-0000-0000-000000000005',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000014', NULL, 'GV014', NULL,
 'Antibiotic + Topical', 'Oxytetracycline Spray + Foot Bath (CuSO₄ 5%)', 'Interdigital Necrobacillosis (Foot Rot) — Left Fore',
 'Topical spray 2x daily + foot bath', 'Topical', 'Twice daily spray + daily foot bath', '7 days',
 '2026-06-03', '08:30:00', true,
 '2026-06-10', 'Check hoof on 2026-06-10. Trim if required. Mild lameness — should resolve by end of treatment.',
 'Dr. Anand Kumar', 'BT-OXY-2026-05', 280.00,
 0, NULL,
 true, 'Mild swelling between claws, slight lameness. Early detection — good prognosis.')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 17. TREATMENT ADMINISTRATION DETAILS
-- =====================================================================
INSERT INTO treatment_administration_details
  (id, treatment_id, administration_date, administration_time,
   administration_route, frequency, duration, notes, admin_id, is_active)
VALUES
-- T01 Mastitis Day 1–3
('ab000000-0000-0000-0001-000000000101','a9000000-0000-0000-0000-000000000001','2026-06-05','08:00:00','Intramuscular','Once daily','Day 1 of 5','Administered by Dr. Narasimha Rao. Cow restrained in crush.','5f845652-eda2-4e6e-990c-6e729786e863',true),
('ab000000-0000-0000-0001-000000000102','a9000000-0000-0000-0000-000000000001','2026-06-06','08:15:00','Intramuscular','Once daily','Day 2 of 5','Swelling slightly reduced.','5f845652-eda2-4e6e-990c-6e729786e863',true),
('ab000000-0000-0000-0001-000000000103','a9000000-0000-0000-0000-000000000001','2026-06-07','08:10:00','Intramuscular','Once daily','Day 3 of 5','Quarter less painful on palpation.','5f845652-eda2-4e6e-990c-6e729786e863',true),
-- T03 Navel ill — 3 doses
('ab000000-0000-0000-0003-000000000301','a9000000-0000-0000-0000-000000000003','2026-05-22','07:30:00','Intramuscular','Every 48 hours','Dose 1 of 3','Calf weighed: 31 kg. Dose calculated.','5f845652-eda2-4e6e-990c-6e729786e863',false),
('ab000000-0000-0000-0003-000000000302','a9000000-0000-0000-0000-000000000003','2026-05-24','07:30:00','Intramuscular','Every 48 hours','Dose 2 of 3','Navel discharge reducing.','5f845652-eda2-4e6e-990c-6e729786e863',false),
('ab000000-0000-0000-0003-000000000303','a9000000-0000-0000-0000-000000000003','2026-05-26','07:30:00','Intramuscular','Every 48 hours','Dose 3 of 3','Navel clean and dry. Treatment course complete.','5f845652-eda2-4e6e-990c-6e729786e863',false),
-- T04 Milk fever (single IV)
('ab000000-0000-0000-0004-000000000401','a9000000-0000-0000-0000-000000000004','2026-05-04','05:30:00','Intravenous','Single dose','Complete','400 ml calcium IV over 15 minutes. Cow stood up within 50 minutes.','5f845652-eda2-4e6e-990c-6e729786e863',false),
-- T05 Foot rot — first 3 days
('ab000000-0000-0000-0005-000000000501','a9000000-0000-0000-0000-000000000005','2026-06-03','08:30:00','Topical','Twice daily','Day 1','Initial treatment. Hoof trimmed and cleaned before spray.','5f845652-eda2-4e6e-990c-6e729786e863',true),
('ab000000-0000-0000-0005-000000000502','a9000000-0000-0000-0000-000000000005','2026-06-04','08:20:00','Topical','Twice daily','Day 2','Lameness score improved from 3 to 2.','5f845652-eda2-4e6e-990c-6e729786e863',true),
('ab000000-0000-0000-0005-000000000503','a9000000-0000-0000-0000-000000000005','2026-06-05','08:25:00','Topical','Twice daily','Day 3','Foot bath completed. Swelling reducing.','5f845652-eda2-4e6e-990c-6e729786e863',true)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 18. VACCINATIONS
-- =====================================================================
INSERT INTO vaccinations (
  id, admin_id, cow_id, calf_id, block_id,
  vaccine_name, disease, vaccine_type, animal_category,
  manufacturer, batch_number, dosage, route, administrator,
  scheduled_date, administered_date, next_due_date,
  status, booster_required, has_side_effects,
  remarks, is_active
) VALUES

-- V01 — FMD Vaccination — all cattle — Scheduled
('ac000000-0000-0000-0000-000000000001',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 NULL, NULL, NULL,
 'FMD Vaccine (Aftovax O,A,Asia 1)', 'Foot and Mouth Disease', 'Killed/Inactivated', 'All Cattle',
 'Indian Immunologicals Ltd.', 'FMD-2026-06-A', '2 ml', 'Subcutaneous', 'Dr. Narasimha Rao',
 '2026-06-20', NULL, '2026-12-20',
 'Scheduled', true, false,
 'Biannual FMD vaccination — entire herd including calves > 4 months. Schedule confirmed with District Veterinary Officer.', true),

-- V02 — Black Quarter — all cattle — Completed
('ac000000-0000-0000-0000-000000000002',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 NULL, NULL, NULL,
 'BQ Vaccine (Blanthax)', 'Black Quarter (Clostridium chauvoei)', 'Live Attenuated', 'Cattle 6 months and above',
 'Hester Biosciences Ltd.', 'BQ-2026-03-B', '5 ml', 'Subcutaneous', 'Dr. Anand Kumar',
 '2026-04-15', '2026-04-15', '2027-04-15',
 'Completed', false, false,
 'Annual vaccination completed. All 15 cows vaccinated. No adverse reactions observed.', true),

-- V03 — Brucellosis S19 — heifers only — Completed
('ac000000-0000-0000-0000-000000000003',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000013', NULL, NULL,
 'Brucella Abortus Strain 19 (S19)', 'Brucellosis', 'Live Attenuated', 'Female calves 4-8 months',
 'Indian Veterinary Research Institute (IVRI)', 'BR-2026-02-C', '2 ml', 'Subcutaneous', 'Dr. Narasimha Rao',
 '2026-03-20', '2026-03-20', NULL,
 'Completed', false, false,
 'One-time vaccination for heifer GV013/Suma. Completed before first service. Certificate issued.', true),

-- V04 — Theileriosis (Tick Fever) — Scheduled
('ac000000-0000-0000-0000-000000000004',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 NULL, NULL, NULL,
 'Theileria Vaccine (Rakshavac-T)', 'Theileriosis (East Coast Fever / Tick Fever)', 'Live', 'Cattle',
 'Indian Immunologicals Ltd.', NULL, '2 ml', 'Subcutaneous', 'Dr. Narasimha Rao',
 '2026-07-15', NULL, NULL,
 'Scheduled', false, false,
 'Pre-monsoon tick season vaccination. Schedule ahead of July-September peak tick activity period.', true),

-- V05 — Hemorrhagic Septicaemia — Completed
('ac000000-0000-0000-0000-000000000005',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 NULL, NULL, NULL,
 'HS Vaccine (Somulose)', 'Haemorrhagic Septicaemia (Pasteurella)', 'Killed', 'All Cattle',
 'Hester Biosciences Ltd.', 'HS-2026-04-D', '5 ml', 'Intramuscular', 'Dr. Anand Kumar',
 '2026-04-15', '2026-04-15', '2027-04-15',
 'Completed', false, false,
 'Combined with BQ vaccination on same day. All animals vaccinated.', true),

-- V06 — Calf Vaccination — CA001, CA005 (due)
('ac000000-0000-0000-0000-000000000006',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 NULL, 'e0000000-0000-0000-0000-000000000001', NULL,
 'FMD Calf Vaccine', 'Foot and Mouth Disease', 'Killed/Inactivated', 'Calves > 4 months',
 'Indian Immunologicals Ltd.', NULL, '1 ml', 'Subcutaneous', NULL,
 '2026-09-04', NULL, NULL,
 'Scheduled', false, false,
 'CA001 Preethi — first FMD vaccination due at 4 months (2026-09-04).', true)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 19. VACCINATION ADMINISTRATION DETAILS
-- =====================================================================
INSERT INTO vaccination_administration_details
  (id, vaccination_id, cow_tag_number, administrator_name,
   administration_date, actual_dosage, actual_batch_number, administration_status)
VALUES
-- BQ vaccination (V02) — sample cow records
('ad000000-0000-0000-0002-000000000201','ac000000-0000-0000-0000-000000000002','GV001','Dr. Anand Kumar','2026-04-15','5 ml','BQ-2026-03-B','Administered'),
('ad000000-0000-0000-0002-000000000202','ac000000-0000-0000-0000-000000000002','GV002','Dr. Anand Kumar','2026-04-15','5 ml','BQ-2026-03-B','Administered'),
('ad000000-0000-0000-0002-000000000203','ac000000-0000-0000-0000-000000000002','GV003','Dr. Anand Kumar','2026-04-15','5 ml','BQ-2026-03-B','Administered'),
('ad000000-0000-0000-0002-000000000204','ac000000-0000-0000-0000-000000000002','GV007','Dr. Anand Kumar','2026-04-15','5 ml','BQ-2026-03-B','Administered'),
('ad000000-0000-0000-0002-000000000205','ac000000-0000-0000-0000-000000000002','GV011','Dr. Anand Kumar','2026-04-15','5 ml','BQ-2026-03-B','Administered'),
-- HS vaccination (V05)
('ad000000-0000-0000-0005-000000000501','ac000000-0000-0000-0000-000000000005','GV001','Dr. Anand Kumar','2026-04-15','5 ml','HS-2026-04-D','Administered'),
('ad000000-0000-0000-0005-000000000502','ac000000-0000-0000-0000-000000000005','GV002','Dr. Anand Kumar','2026-04-15','5 ml','HS-2026-04-D','Administered'),
('ad000000-0000-0000-0005-000000000503','ac000000-0000-0000-0000-000000000005','GV003','Dr. Anand Kumar','2026-04-15','5 ml','HS-2026-04-D','Administered')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 20. ISSUES REPORTS
-- =====================================================================
INSERT INTO issues_reports
  (id, admin_id, cow_id, calf_id, cow_tag, calf_tag,
   issue_type, issue_name, description, notes,
   treatment_given, priority, immediate_action_required, is_active)
VALUES
('ae000000-0000-0000-0000-000000000001',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000011', NULL, 'GV011', NULL,
 'Udder Health', 'Acute Clinical Mastitis — Right Rear Quarter',
 'GV011 Anitha presented with acute mastitis in the right rear quarter on 2026-06-04. Quarter is hot, swollen, and painful. Milk is watery with clots. CMT grade 3+. Cow off feed and running fever (39.8°C).',
 'Milk from affected quarter being discarded. Monitor temperature twice daily. Isolate from milking herd.',
 'Enrofloxacin 5% IM — 5-day course commenced 2026-06-05. Oxytocin to flush quarter twice daily.',
 'Critical', true, true),

('ae000000-0000-0000-0000-000000000002',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000008', NULL, 'GV008', NULL,
 'Reproduction', 'Prolonged Anoestrus — Post-Calving',
 'GV008 Radha has not cycled regularly since calving. Two AI services performed — both resulting in negative pregnancy checks. Ovarian cyst suspected. BCS 2.5 (low).',
 'Vet consultation completed 2026-05-25. GnRH given. Second AI also negative. CIDR protocol being planned.',
 'GnRH injection 2026-05-25. Second AI 2026-05-16 — negative. Consider CIDR-PGF2α synchronisation.',
 'Medium', false, true),

('ae000000-0000-0000-0000-000000000003',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 NULL, 'e0000000-0000-0000-0000-000000000003', NULL, 'CA003',
 'Calf Health', 'Navel Ill (Omphalitis) — Now Resolved',
 'CA003 Bhavya presented with swollen, discharging navel at 3 days old (2026-05-22). Navel moist with purulent discharge. Calf slightly dull but still feeding.',
 'Treated promptly. Responded well. Navel fully healed by 2026-06-01.',
 'Oxytetracycline LA injection — 3 doses over 5 days. Navel cleaned and dried with iodine daily.',
 'High', false, false),

('ae000000-0000-0000-0000-000000000004',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000015', NULL, 'GV015', NULL,
 'Reproduction', 'Extended Post-Calving Anoestrus',
 'GV015 Latha calved in early 2026. Now in 2nd month of lactation with no confirmed pregnancy. Irregular heat signs only. Two AI attempts — both negative pregnancy checks.',
 'BCS 3.0 — adequate. Not nutritional. May be sub-clinical endometritis or delayed ovarian activity for first-lactation cow.',
 'First AI 2026-05-21 — negative. CIDR protocol discussion with vet pending.',
 'Low', false, true),

('ae000000-0000-0000-0000-000000000005',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000014', NULL, 'GV014', NULL,
 'Hoof / Lameness', 'Foot Rot — Left Fore Hoof',
 'GV014 Rekha observed limping during morning movement to paddock on 2026-06-03. Interdigital space swollen and foul-smelling. Classic presentation of foot rot (interdigital necrobacillosis).',
 'Early detection. Hoof cleaned and trimmed. Treatment started same day.',
 'Oxytetracycline spray + Copper Sulphate foot bath. Lameness score improving.',
 'Medium', false, true)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 21. VET VISITS
-- =====================================================================
INSERT INTO vet_visits
  (id, admin_id, vet_name, vet_phone, visit_date,
   purpose, cows_seen, total_cows, cost, notes,
   follow_up_date, is_active)
VALUES
('af000000-0000-0000-0000-000000000001',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'Dr. Narasimha Rao (Farm Vet)', '+918912345678',
 '2026-06-05',
 'Emergency call — Mastitis diagnosis (GV011). Reproductive examination for open cows (GV008, GV015). General herd inspection.',
 ARRAY['GV011','GV008','GV015','GV013','GV014'], 5,
 1800.00,
 'GV011 diagnosed with acute mastitis — Enrofloxacin prescribed. GV008 and GV015 discussed CIDR protocol. GV013 checked — imminent calving within 30 days.',
 '2026-06-12', true),

('af000000-0000-0000-0000-000000000002',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'Dr. Narasimha Rao (Farm Vet)', '+918912345678',
 '2026-05-20',
 'Routine monthly herd health check. Pregnancy confirmation for dry cows. BCS scoring assistance.',
 ARRAY['GV004','GV005','GV006','GV013','GV001','GV002','GV003'], 7,
 1200.00,
 'All pregnant cows confirmed and progressing well. GV013 entered close-up period — moved to Calving Pen. BCS scored for 12 cows. No urgent issues found.',
 '2026-06-20', true),

('af000000-0000-0000-0000-000000000003',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'Dr. Suresh Babu (AI Specialist)', '+919849012345',
 '2026-06-02',
 'Planned AI service visit — GV014 Rekha (strong heat observed 2026-06-01). Semen quality check and insemination.',
 ARRAY['GV014'], 1,
 600.00,
 'GV014 inseminated with HF semen (batch STR-HF-B122). Good cervical access. AI performed at optimal time — 24h post-standing heat. Pregnancy check recommended 21 days post-service.',
 '2026-06-23', true)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 22. FEED CONSUMPTION ENTRIES  (Block A — 3 days of feed records)
-- =====================================================================
INSERT INTO feed_consumption_entries (
  id, admin_id, block_id, entry_date, same_feed_for_all,
  morning_concentrate, evening_concentrate,
  morning_dry_grass, evening_dry_grass,
  morning_green_grass, evening_green_grass,
  morning_mineral, evening_mineral,
  morning_salts, evening_salts
) VALUES

-- Block A (Milking Shed) — 2026-06-06
('fc000000-0000-0000-0000-000000000001',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'b0000000-0000-0000-0000-000000000001', '2026-06-06', true,
 48.00, 48.00, 60.00, 60.00, 200.00, 200.00, 1.20, 1.20, 0.40, 0.40),

-- Block A (Milking Shed) — 2026-06-07
('fc000000-0000-0000-0000-000000000002',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'b0000000-0000-0000-0000-000000000001', '2026-06-07', true,
 48.00, 48.00, 60.00, 60.00, 200.00, 200.00, 1.20, 1.20, 0.40, 0.40),

-- Block A (Milking Shed) — 2026-06-08
('fc000000-0000-0000-0000-000000000003',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'b0000000-0000-0000-0000-000000000001', '2026-06-08', true,
 48.00, 48.00, 60.00, 60.00, 200.00, 200.00, 1.20, 1.20, 0.40, 0.40),

-- Block B (Dry Cow Block) — 2026-06-07
('fc000000-0000-0000-0000-000000000004',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'b0000000-0000-0000-0000-000000000002', '2026-06-07', true,
 12.00, 12.00, 30.00, 30.00, 90.00, 90.00, 0.60, 0.60, 0.20, 0.20),

-- Block C (Calving Pen) — 2026-06-07
('fc000000-0000-0000-0000-000000000005',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'b0000000-0000-0000-0000-000000000003', '2026-06-07', true,
 4.00, 4.00, 12.00, 12.00, 40.00, 40.00, 0.30, 0.30, 0.10, 0.10),

-- Block D (Heifer Block) — 2026-06-07
('fc000000-0000-0000-0000-000000000006',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'b0000000-0000-0000-0000-000000000004', '2026-06-07', true,
 6.00, 6.00, 15.00, 15.00, 50.00, 50.00, 0.30, 0.30, 0.10, 0.10),

-- Block E (Sick Bay) — 2026-06-07
('fc000000-0000-0000-0000-000000000007',
 '5f845652-eda2-4e6e-990c-6e729786e863',
 'b0000000-0000-0000-0000-000000000005', '2026-06-07', true,
 2.00, 2.00, 5.00, 5.00, 15.00, 15.00, 0.15, 0.15, 0.05, 0.05)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 23. FEED ITEM ENTRIES  (linked to feed entries above)
-- =====================================================================
INSERT INTO feed_item_entries
  (id, admin_id, feed_entry_id, inventory_item_id,
   morning_quantity, evening_quantity)
VALUES
-- Block A concentrate + hay + silage + mineral
('ba000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000001','a4000000-0000-0000-0000-000000000001',48.00,48.00),
('ba000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000001','a4000000-0000-0000-0000-000000000002',60.00,60.00),
('ba000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000001','a4000000-0000-0000-0000-000000000003',200.00,200.00),
('ba000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000001','a4000000-0000-0000-0000-000000000004',1.20,1.20),
('ba000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000001','a4000000-0000-0000-0000-000000000005',0.40,0.40),
-- Block A day 2
('ba000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000002','a4000000-0000-0000-0000-000000000001',48.00,48.00),
('ba000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000002','a4000000-0000-0000-0000-000000000002',60.00,60.00),
('ba000000-0000-0000-0000-000000000008','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000002','a4000000-0000-0000-0000-000000000003',200.00,200.00),
('ba000000-0000-0000-0000-000000000009','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000002','a4000000-0000-0000-0000-000000000004',1.20,1.20),
-- Block B dry cows
('ba000000-0000-0000-0000-000000000010','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000004','a4000000-0000-0000-0000-000000000001',12.00,12.00),
('ba000000-0000-0000-0000-000000000011','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000004','a4000000-0000-0000-0000-000000000002',30.00,30.00),
('ba000000-0000-0000-0000-000000000012','5f845652-eda2-4e6e-990c-6e729786e863','fc000000-0000-0000-0000-000000000004','a4000000-0000-0000-0000-000000000003',90.00,90.00)
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 24. INVENTORY TRANSACTIONS  (In and Out movements)
-- =====================================================================
INSERT INTO inventory_transactions
  (id, admin_id, inventory_item_id, transaction_type, quantity,
   reason, transaction_date)
VALUES
-- STOCK IN — monthly deliveries
('bb000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000001','In', 500.00,'Monthly concentrate delivery from Andhra Agro Feeds','2026-06-01 10:00:00'),
('bb000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000002','In',1000.00,'Hay delivery — Sai Fodder Suppliers','2026-06-01 11:00:00'),
('bb000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000003','In',2000.00,'Maize silage delivery','2026-06-01 12:00:00'),
('bb000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000004','In',  25.00,'Mineral mixture restocked','2026-06-01 14:00:00'),
('bb000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000006','In',  10.00,'Enrofloxacin — monthly veterinary order','2026-06-03 09:00:00'),
('bb000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000012','In',   5.00,'Teat dip solution restocked — 5 litres','2026-06-01 14:30:00'),
-- STOCK OUT — daily feed usage (sample 3 days)
('bb000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000001','Out',112.00,'Daily feed — all blocks 2026-06-06','2026-06-06 08:00:00'),
('bb000000-0000-0000-0000-000000000008','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000002','Out',222.00,'Daily hay — all blocks 2026-06-06','2026-06-06 08:00:00'),
('bb000000-0000-0000-0000-000000000009','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000003','Out',790.00,'Daily silage — all blocks 2026-06-06','2026-06-06 08:00:00'),
('bb000000-0000-0000-0000-000000000010','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000001','Out',112.00,'Daily feed — all blocks 2026-06-07','2026-06-07 08:00:00'),
('bb000000-0000-0000-0000-000000000011','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000002','Out',222.00,'Daily hay — all blocks 2026-06-07','2026-06-07 08:00:00'),
('bb000000-0000-0000-0000-000000000012','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000003','Out',790.00,'Daily silage — all blocks 2026-06-07','2026-06-07 08:00:00'),
-- Treatment items used
('bb000000-0000-0000-0000-000000000013','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000006','Out',  3.00,'Enrofloxacin — mastitis treatment GV011 (3 days)','2026-06-07 08:30:00'),
('bb000000-0000-0000-0000-000000000014','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000008','Out',  1.00,'Calcium borogluconate IV — GV001 milk fever','2026-05-04 05:30:00'),
('bb000000-0000-0000-0000-000000000015','5f845652-eda2-4e6e-990c-6e729786e863','a4000000-0000-0000-0000-000000000012','Out',  0.50,'Teat dip — daily milking shed use 2026-06-07','2026-06-07 17:00:00')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 25. ANIMAL MOVEMENTS  (10 key movements)
-- =====================================================================
INSERT INTO animal_movements
  (id, admin_id, cow_id, calf_id,
   movement_date, from_block_id, to_block_id,
   from_paddock, to_paddock, from_shed, to_shed,
   data_source, reason)
VALUES
-- GV011 moved to Sick Bay on mastitis diagnosis
('bd000000-0000-0000-0000-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000011', NULL,
 '2026-06-04 10:00:00+05:30',
 'b0000000-0000-0000-0000-000000000001','b0000000-0000-0000-0000-000000000005',
 'North Paddock',NULL,'Milking Shed A','Sick Bay',
 'manual','Acute mastitis diagnosis — moved to isolation for treatment and to prevent cross-contamination'),

-- GV006 moved to Dry Cow Block at dry-off
('bd000000-0000-0000-0000-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000006', NULL,
 '2026-04-10 08:00:00+05:30',
 'b0000000-0000-0000-0000-000000000001','b0000000-0000-0000-0000-000000000002',
 'South Paddock',NULL,'Milking Shed A','Dry Cow Block',
 'manual','Dried off — lactation complete. Moving to dry cow ration and reduced stress environment'),

-- GV013 moved to Calving Pen (close-up)
('bd000000-0000-0000-0000-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000013', NULL,
 '2026-06-01 09:00:00+05:30',
 'b0000000-0000-0000-0000-000000000002','b0000000-0000-0000-0000-000000000003',
 NULL,NULL,'Dry Cow Block','Calving Pen',
 'manual','Entered 30-day pre-calving period. Moved for daily monitoring and transition feeding'),

-- CA002 moved to Heifer Block after weaning
('bd000000-0000-0000-0000-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',
 NULL,'e0000000-0000-0000-0000-000000000002',
 '2026-06-01 08:00:00+05:30',
 'b0000000-0000-0000-0000-000000000003','b0000000-0000-0000-0000-000000000004',
 NULL,NULL,'Calving Pen','Heifer Block',
 'manual','Weaned at 48 days — moved to heifer group on starter concentrate'),

-- CA004 moved to Heifer Block after weaning
('bd000000-0000-0000-0000-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',
 NULL,'e0000000-0000-0000-0000-000000000004',
 '2026-05-30 08:00:00+05:30',
 'b0000000-0000-0000-0000-000000000003','b0000000-0000-0000-0000-000000000004',
 NULL,NULL,'Calving Pen','Heifer Block',
 'manual','Weaned at 61 days — good weight gain. Transitioned to group calf pen'),

-- CA006 moved to Heifer Block after weaning
('bd000000-0000-0000-0000-000000000006','5f845652-eda2-4e6e-990c-6e729786e863',
 NULL,'e0000000-0000-0000-0000-000000000006',
 '2026-05-10 08:00:00+05:30',
 'b0000000-0000-0000-0000-000000000003','b0000000-0000-0000-0000-000000000004',
 NULL,NULL,'Calving Pen','Heifer Block',
 'manual','Weaned at 61 days. Excellent growth — future milker from top producer GV012'),

-- Morning paddock movements (milking herd rotation — 2026-06-07)
('bd000000-0000-0000-0000-000000000007','5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000001', NULL,
 '2026-06-07 06:30:00+05:30',
 'b0000000-0000-0000-0000-000000000001',NULL,
 'North Paddock','South Paddock',NULL,NULL,
 'manual','Daily paddock rotation — North to South'),

('bd000000-0000-0000-0000-000000000008','5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000012', NULL,
 '2026-06-07 06:30:00+05:30',
 'b0000000-0000-0000-0000-000000000001',NULL,
 'West Paddock','East Paddock',NULL,NULL,
 'manual','Daily paddock rotation — West to East'),

-- GV004 moved from milking block to dry block after pregnancy confirmation
('bd000000-0000-0000-0000-000000000009','5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000004', NULL,
 '2025-12-12 09:00:00+05:30',
 'b0000000-0000-0000-0000-000000000001','b0000000-0000-0000-0000-000000000002',
 'South Paddock',NULL,'Milking Shed A','Dry Cow Block',
 'manual','Pregnancy confirmed 2025-12-10. Dried off and moved to dry cow management group'),

-- GV005 moved to dry block
('bd000000-0000-0000-0000-000000000010','5f845652-eda2-4e6e-990c-6e729786e863',
 'c0000000-0000-0000-0000-000000000005', NULL,
 '2026-02-01 09:00:00+05:30',
 'b0000000-0000-0000-0000-000000000001','b0000000-0000-0000-0000-000000000002',
 'East Paddock',NULL,'Milking Shed A','Dry Cow Block',
 'manual','Dried off at 7 months pregnant. Moved to dry group for pre-calving transition feeding')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- 26. HERD EVENTS  (audit trail of key farm events)
-- =====================================================================
INSERT INTO herd_events
  (id, admin_id, cow_id, calf_id, event_type, event_date,
   recorded_by_name, recorded_by_role, notes, payload)
VALUES
-- Calvings
('be000000-0000-0000-0001-000000000101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001',NULL,'calving','2026-05-04 04:30:00+05:30','Ravi Kumar','manager','GV001 Lakshmi calved. Heifer calf CA001 born. Milk fever treated.','{"calving_ease": 1, "calf_tag": "CA001", "calf_sex": "Female"}'),
('be000000-0000-0000-0003-000000000301','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000003',NULL,'calving','2026-04-14 03:15:00+05:30','Suresh Rao','staff','GV003 Savitri calved. Bull calf CA002 born. Uncomplicated.','{"calving_ease": 1, "calf_tag": "CA002", "calf_sex": "Male"}'),
('be000000-0000-0000-0007-000000000701','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000007',NULL,'calving','2026-05-19 05:00:00+05:30','Ravi Kumar','manager','GV007 Geetha calved. Heifer calf CA003 born. First calving.','{"calving_ease": 1, "calf_tag": "CA003", "calf_sex": "Female"}'),
('be000000-0000-0000-0009-000000000901','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000009',NULL,'calving','2026-03-30 04:00:00+05:30','Ravi Kumar','manager','GV009 Kavitha calved. Bull calf CA004 born.','{"calving_ease": 1, "calf_tag": "CA004", "calf_sex": "Male"}'),
('be000000-0000-0000-0010-000001000101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000010',NULL,'calving','2026-05-24 05:30:00+05:30','Ravi Kumar','manager','GV010 Sita calved. Large heifer calf CA005 born.','{"calving_ease": 1, "calf_tag": "CA005", "calf_sex": "Female"}'),
('be000000-0000-0000-0012-000001200101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000012',NULL,'calving','2026-03-10 03:30:00+05:30','Ravi Kumar','manager','GV012 Priya calved. 5th calving. Heifer calf CA006 born.','{"calving_ease": 1, "calf_tag": "CA006", "calf_sex": "Female"}'),
-- Births (calf side)
('be000000-0000-0000-ca01-000000000001','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000001','birth','2026-05-04 04:30:00+05:30','Ravi Kumar','manager','CA001 Preethi born. Female HF calf. 32 kg.','{"birth_weight_kg": 32.0, "dam_tag": "GV001"}'),
('be000000-0000-0000-ca02-000000000002','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000002','birth','2026-04-14 03:15:00+05:30','Suresh Rao','staff','CA002 Raju born. Male HF×Jersey calf. 30 kg.','{"birth_weight_kg": 30.0, "dam_tag": "GV003"}'),
('be000000-0000-0000-ca03-000000000003','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000003','birth','2026-05-19 05:00:00+05:30','Ravi Kumar','manager','CA003 Bhavya born. Female HF×Jersey calf. 29 kg.','{"birth_weight_kg": 29.0, "dam_tag": "GV007"}'),
('be000000-0000-0000-ca04-000000000004','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000004','birth','2026-03-30 04:00:00+05:30','Ravi Kumar','manager','CA004 Babu born. Male Jersey calf. 22 kg.','{"birth_weight_kg": 22.0, "dam_tag": "GV009"}'),
('be000000-0000-0000-ca05-000000000005','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000005','birth','2026-05-24 05:30:00+05:30','Ravi Kumar','manager','CA005 Nandini born. Female HF calf. 33 kg.','{"birth_weight_kg": 33.0, "dam_tag": "GV010"}'),
('be000000-0000-0000-ca06-000000000006','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000006','birth','2026-03-10 03:30:00+05:30','Ravi Kumar','manager','CA006 Chetan born. Female HF×Jersey calf. 31 kg.','{"birth_weight_kg": 31.0, "dam_tag": "GV012"}'),
-- Colostrum given
('be000000-0000-0000-ca01-000000000011','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000001','colostrum_given','2026-05-04 06:30:00+05:30','Ravi Kumar','manager','CA001 — 3.5L colostrum within 2 hours of birth.','{"volume_l": 3.5}'),
('be000000-0000-0000-ca03-000000000031','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000003','colostrum_given','2026-05-19 07:00:00+05:30','Ravi Kumar','manager','CA003 — 2.5L colostrum given by bottle.','{"volume_l": 2.5}'),
('be000000-0000-0000-ca05-000000000051','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000005','colostrum_given','2026-05-24 06:00:00+05:30','Ravi Kumar','manager','CA005 — 3.5L colostrum. Strong suckle.','{"volume_l": 3.5}'),
-- Weanings
('be000000-0000-0000-ca02-000000000021','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000002','weaning','2026-06-01 08:00:00+05:30','Ravi Kumar','manager','CA002 Raju weaned at 48 days. Weight 55 kg.','{"weaning_weight_kg": 55.0, "age_days": 48}'),
('be000000-0000-0000-ca04-000000000041','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000004','weaning','2026-05-30 08:00:00+05:30','Ravi Kumar','manager','CA004 Babu weaned at 61 days. Weight 53 kg.','{"weaning_weight_kg": 53.0, "age_days": 61}'),
('be000000-0000-0000-ca06-000000000061','5f845652-eda2-4e6e-990c-6e729786e863',NULL,'e0000000-0000-0000-0000-000000000006','weaning','2026-05-10 08:00:00+05:30','Ravi Kumar','manager','CA006 Chetan weaned at 61 days. Weight 68 kg. Excellent ADG.','{"weaning_weight_kg": 68.0, "age_days": 61}'),
-- Dry-off
('be000000-0000-0000-0006-000000000601','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000006',NULL,'dry_off','2026-04-10 08:00:00+05:30','Ravi Kumar','manager','GV006 Meena dried off. Teat sealant applied. Moved to Dry Cow Block.','{"dry_off_reason": "Planned dry period", "days_dry_planned": 60}'),
-- Heat detections
('be000000-0000-0000-0008-000000000801','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008',NULL,'heat_detected','2026-05-15 06:00:00+05:30','Suresh Rao','staff','GV008 Radha — heat detected. Standing heat. Strong signs.','{"intensity": 2, "signs": ["standing heat", "tail raising"]}'),
('be000000-0000-0000-0014-000001400101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000014',NULL,'heat_detected','2026-06-01 05:30:00+05:30','Suresh Rao','staff','GV014 Rekha — strong heat. Clear discharge. Bellowing.','{"intensity": 3, "signs": ["standing heat", "clear discharge", "bellowing"]}'),
-- AI services
('be000000-0000-0000-0014-000001400201','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000014',NULL,'ai_service','2026-06-02 08:00:00+05:30','Dr. Suresh Babu','staff','GV014 Rekha — AI service performed. HF semen batch STR-HF-B122.','{"bull_code": "STR-HF-B122", "technician": "Dr. Suresh Babu", "service_number": 1}'),
-- Pregnancy confirmations
('be000000-0000-0000-0004-000000000401','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000004',NULL,'pregnancy_check_positive','2025-12-10 10:00:00+05:30','Dr. Narasimha Rao','staff','GV004 Durga — pregnancy confirmed. Expected calving 2026-07-15.','{"method": "rectal_palpation", "expected_calving": "2026-07-15"}'),
('be000000-0000-0000-0005-000000000501','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000005',NULL,'pregnancy_check_positive','2026-01-15 10:00:00+05:30','Dr. Narasimha Rao','staff','GV005 Parvati — pregnancy confirmed by ultrasound. Expected 2026-08-20.','{"method": "ultrasound", "expected_calving": "2026-08-20"}'),
-- Negative pregnancy check
('be000000-0000-0000-0008-000000000802','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000008',NULL,'pregnancy_check_negative','2026-06-01 10:00:00+05:30','Dr. Narasimha Rao','staff','GV008 Radha — pregnancy check negative. CIDR protocol to be discussed.','{"method": "rectal_palpation", "service_date": "2026-05-16"}'),
-- Status changes
('be000000-0000-0000-0011-000001100101','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000011',NULL,'status_change','2026-06-04 10:00:00+05:30','Ravi Kumar','manager','GV011 Anitha — status changed to Sick. Mastitis confirmed.','{"from_status": "Lactating", "to_status": "Sick", "reason": "Acute mastitis"}'),
-- Weight recorded events
('be000000-0000-0000-0001-000000000111','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000001',NULL,'weight_recorded','2026-05-28 07:30:00+05:30','Ravi Kumar','manager','GV001 monthly weigh — 510 kg.','{"weight_kg": 510.0}'),
('be000000-0000-0000-0012-000001200111','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000012',NULL,'weight_recorded','2026-05-28 07:30:00+05:30','Ravi Kumar','manager','GV012 monthly weigh — 470 kg.','{"weight_kg": 470.0}'),
-- Movement events
('be000000-0000-0000-0011-000001100201','5f845652-eda2-4e6e-990c-6e729786e863','c0000000-0000-0000-0000-000000000011',NULL,'movement','2026-06-04 10:00:00+05:30','Ravi Kumar','manager','GV011 moved from Milking Shed A to Sick Bay.','{"from_block": "Milking Shed A", "to_block": "Sick Bay", "reason": "Mastitis isolation"}')
ON CONFLICT DO NOTHING;

-- =====================================================================
-- VERIFICATION QUERIES  (run after inserting to confirm counts)
-- =====================================================================
-- SELECT 'farm_settings'       , count(*) FROM farm_settings        UNION ALL
-- SELECT 'staff_users'         , count(*) FROM staff_users          UNION ALL
-- SELECT 'blocks'              , count(*) FROM blocks               UNION ALL
-- SELECT 'paddocks'            , count(*) FROM paddocks             UNION ALL
-- SELECT 'herd_groups'         , count(*) FROM herd_groups          UNION ALL
-- SELECT 'inventory_items'     , count(*) FROM inventory_items      UNION ALL
-- SELECT 'cows'                , count(*) FROM cows                 UNION ALL
-- SELECT 'calves'              , count(*) FROM calves               UNION ALL
-- SELECT 'milk_production_entries', count(*) FROM milk_production_entries UNION ALL
-- SELECT 'bulk_tank_entries'   , count(*) FROM bulk_tank_entries    UNION ALL
-- SELECT 'bcs_records'         , count(*) FROM bcs_records          UNION ALL
-- SELECT 'weight_records'      , count(*) FROM weight_records       UNION ALL
-- SELECT 'reproduction_records', count(*) FROM reproduction_records UNION ALL
-- SELECT 'treatments'          , count(*) FROM treatments           UNION ALL
-- SELECT 'treatment_admin_details', count(*) FROM treatment_administration_details UNION ALL
-- SELECT 'vaccinations'        , count(*) FROM vaccinations         UNION ALL
-- SELECT 'vaccination_admin_details', count(*) FROM vaccination_administration_details UNION ALL
-- SELECT 'issues_reports'      , count(*) FROM issues_reports       UNION ALL
-- SELECT 'vet_visits'          , count(*) FROM vet_visits           UNION ALL
-- SELECT 'feed_consumption'    , count(*) FROM feed_consumption_entries UNION ALL
-- SELECT 'feed_item_entries'   , count(*) FROM feed_item_entries    UNION ALL
-- SELECT 'inventory_transactions', count(*) FROM inventory_transactions UNION ALL
-- SELECT 'animal_movements'    , count(*) FROM animal_movements     UNION ALL
-- SELECT 'herd_events'         , count(*) FROM herd_events;
