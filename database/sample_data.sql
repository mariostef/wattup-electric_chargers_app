-- Auto-generated sample data
SET FOREIGN_KEY_CHECKS=0;
START TRANSACTION;

INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('opsaltis', 'vikentia.zannikou@example.org', '(vbhGpqL1s', 'Ματθαίος Χουχουλής', '+30 6945 751116', 'client');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('zspanochristodoulou', 'vavasi.andronikos@example.net', 'Eg&2okXxzo', 'Αίας Ξηρογιάννης', '+30 6911 792966', 'client');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('kornilios27', 'xkarakosta@example.com', ')9rYaLVwy^', 'Μαριλένα Μέλανι', '+306942426214', 'admin');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('bpantazi', 'ioakeim.varsamia@example.com', 'i*8yRiI7cy', 'Αφροδίτη Μέλανι', '2610 558393', 'admin');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('meimaris.theofilos', 'panagia12@example.org', '$(4qYVIjjD', 'Παύλος-Ίων Ζαραφέτας', '+302133694627', 'admin');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('egiannara', 'promitheas.tsiplikof@example.org', 'sd@4f!OxCf', 'Μελέτιος-Αλέξιος Μπακλάβας', '2210 418291', 'client');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('marotesa81', 'hvardakis@example.net', '%$0YJdAnhB', 'Ραφαήλ Ζώτος', '+302794057471', 'admin');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('lkaminari', 'theodoropoulos.panteleimon@example.com', '!2!jSXd&Ku', 'Προμηθέας Μακρυκώστας', '2438052382', 'admin');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('kavouris.venetia', 'mokas.ira@example.com', 'B*i&1DgL2@', 'Μαρωτέσα Καμινάρη', '+30 2686 425400', 'admin');
INSERT INTO User (username, email, password, full_name, phone, role) VALUES ('tymviou.errikos', 'pgiannakitsas@example.net', '56K0doDU)c', 'Σουλτάνα Συρμού', '2810600990', 'admin');

INSERT INTO Station (station_id, name, address, city, latitude, longitude, operator_name, status) VALUES (1, 'Station Φλώρινα', 'Γραμμένου 33', 'Ερμούπολη', 40.064792, 21.567137, 'WattUp', 1);
INSERT INTO Station (station_id, name, address, city, latitude, longitude, operator_name, status) VALUES (2, 'Station Κόρινθος', 'Σταυρακίου 99', 'Φλώρινα', 39.086375, 21.968148, 'WattUp', 0);
INSERT INTO Station (station_id, name, address, city, latitude, longitude, operator_name, status) VALUES (3, 'Station Ηράκλειο', 'Σπόων 84', 'Ναύπλιο', 38.719888, 21.786906, 'WattUp', 0);
INSERT INTO Station (station_id, name, address, city, latitude, longitude, operator_name, status) VALUES (4, 'Station Αλεξανδρούπολη', 'Αποστόλων 8', 'Μυτιλήνη', 40.224085, 23.4815, 'WattUp', 0);
INSERT INTO Station (station_id, name, address, city, latitude, longitude, operator_name, status) VALUES (5, 'Station Φλώρινα', 'Μπράλου 60', 'Καλαμάτα', 38.080019, 23.586161, 'WattUp', 1);

INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1000', 'Tesla', 23.4815, 40.224085, 'busy', 50, 0.17, NULL, 4);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1001', 'ABB', 21.786906, 38.719888, 'available', 22, 0.46, NULL, 3);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1002', 'EVBox', 23.4815, 40.224085, 'busy', 150, 0.47, NULL, 4);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1003', 'Tesla', 23.4815, 40.224085, 'maintenance', 150, 0.27, NULL, 4);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1004', 'EVBox', 21.786906, 38.719888, 'available', 50, 0.53, NULL, 3);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1005', 'EVBox', 23.4815, 40.224085, 'busy', 50, 0.5, NULL, 4);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1006', 'EVBox', 23.586161, 38.080019, 'busy', 50, 0.29, NULL, 5);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1007', 'Siemens', 21.968148, 39.086375, 'available', 22, 0.54, NULL, 2);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1008', 'Tesla', 21.567137, 40.064792, 'available', 350, 0.44, NULL, 1);
INSERT INTO Charger (charger_id, provider_name, lon, lat, status, cap, kwh_price, reservation_end_time, station_id) VALUES ('CHG-1009', 'Tesla', 21.567137, 40.064792, 'busy', 150, 0.48, NULL, 1);

-- PointStatusLog (Status transitions) - NEW
-- Χρησιμοποιούμε statuses συμβατά με Part 2: available/charging/reserved/malfunction/offline
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1008', '2025-12-16 12:25:00', 'available', 'reserved');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1008', '2025-12-16 12:30:01', 'reserved', 'charging');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1008', '2025-12-16 14:07:01', 'charging', 'available');

INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1009', '2026-01-01 14:48:00', 'available', 'reserved');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1009', '2026-01-01 14:52:41', 'reserved', 'charging');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1009', '2026-01-01 15:35:41', 'charging', 'available');

INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1007', '2025-12-11 08:05:00', 'available', 'reserved');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1007', '2025-12-11 08:11:46', 'reserved', 'charging');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1007', '2025-12-11 09:28:46', 'charging', 'available');

INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1006', '2025-12-29 13:50:00', 'available', 'reserved');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1006', '2025-12-29 13:57:05', 'reserved', 'charging');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1006', '2025-12-29 15:52:05', 'charging', 'available');

INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1000', '2026-01-03 12:15:00', 'available', 'reserved');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1000', '2026-01-03 12:20:00', 'reserved', 'charging');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1000', '2026-01-03 12:49:00', 'charging', 'available');

-- Ένα “σενάριο βλάβης” για να έχετε malfunction/offline στο pointstatus
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1003', '2025-12-18 04:50:00', 'available', 'malfunction');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1003', '2025-12-18 05:07:34', 'malfunction', 'charging');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1003', '2025-12-18 07:00:34', 'charging', 'malfunction');
INSERT INTO PointStatusLog (charger_id, timeref, old_status, new_status) VALUES ('CHG-1003', '2026-01-04 09:00:00', 'malfunction', 'offline');

INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (1, 5, 'CHG-1008', 1, '2025-12-16 12:30:01', '2025-12-16 14:07:01', 40.882, 37, 74, 0.421, 17.21, 16.77, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (2, 10, 'CHG-1008', 1, '2025-12-16 13:19:07', '2025-12-16 13:51:07', 64.492, 18, 61, 0.233, 15.03, 15.66, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (3, 1, 'CHG-1007', 2, '2025-12-11 08:11:46', '2025-12-11 09:28:46', 65.551, 34, 64, 0.302, 19.8, 19.58, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (4, 5, 'CHG-1009', 1, '2026-01-01 14:52:41', '2026-01-01 15:35:41', 38.108, 36, 79, 0.274, 10.44, 11.32, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (5, 9, 'CHG-1003', 4, '2025-12-08 14:27:26', '2025-12-08 15:53:26', 22.406, 30, 66, 0.33, 7.39, 6.95, 'completed');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (6, 7, 'CHG-1000', 4, '2026-01-03 12:20:00', '2026-01-03 12:49:00', 79.216, 30, 71, 0.446, 35.33, 36.19, 'completed');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (7, 10, 'CHG-1008', 1, '2025-12-26 08:55:38', '2025-12-26 10:06:38', 40.079, 25, 58, 0.472, 18.92, 18.62, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (8, 10, 'CHG-1006', 5, '2025-12-29 13:57:05', '2025-12-29 15:52:05', 7.358, 47, 91, 0.473, 3.48, 3.71, 'cancelled');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (9, 9, 'CHG-1008', 1, '2025-12-19 16:55:47', '2025-12-19 17:30:47', 48.599, 22, 52, 0.234, 11.37, 11.51, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (10, 9, 'CHG-1005', 4, '2025-12-09 02:25:54', '2025-12-09 03:12:54', 76.171, 10, 50, 0.374, 28.49, 29.06, 'completed');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (11, 2, 'CHG-1006', 5, '2026-01-03 09:27:11', '2026-01-03 10:04:11', 71.081, 33, 81, 0.379, 26.94, 27.66, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (12, 10, 'CHG-1003', 4, '2025-12-18 05:07:34', '2025-12-18 07:00:34', 14.765, 24, 61, 0.216, 3.19, 3.99, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (13, 4, 'CHG-1005', 4, '2025-12-12 15:59:43', '2025-12-12 17:27:43', 45.22, 31, 66, 0.254, 11.49, 11.32, 'completed');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (14, 1, 'CHG-1006', 5, '2025-12-07 13:56:26', '2025-12-07 15:32:26', 40.065, 29, 59, 0.289, 11.58, 10.91, 'cancelled');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (15, 4, 'CHG-1009', 1, '2025-12-20 21:07:02', '2025-12-20 22:41:02', 20.737, 31, 77, 0.336, 6.97, 7.91, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (16, 6, 'CHG-1001', 3, '2026-01-02 18:53:27', '2026-01-02 20:53:27', 36.602, 10, 50, 0.303, 11.09, 11.76, 'in_progress');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (17, 7, 'CHG-1008', 1, '2026-01-01 20:44:13', '2026-01-01 22:31:13', 38.402, 25, 69, 0.308, 11.83, 12.63, 'cancelled');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (18, 3, 'CHG-1009', 1, '2026-01-01 04:46:40', '2026-01-01 05:13:40', 44.462, 32, 65, 0.482, 21.43, 22.03, 'cancelled');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (19, 6, 'CHG-1001', 3, '2025-12-23 22:07:09', '2025-12-23 22:37:09', 43.636, 48, 97, 0.356, 15.53, 14.99, 'cancelled');
INSERT INTO ChargingSession (session_id, user_id, charger_id, station_id, start_time, end_time, energy_kwh, start_soc, end_soc, price_per_kwh, estimated_cost, final_cost, status) VALUES (20, 3, 'CHG-1006', 5, '2025-12-20 16:35:05', '2025-12-20 18:11:05', 64.508, 46, 91, 0.207, 13.35, 13.19, 'completed');

-- PointStatusTransition (transitions)
INSERT INTO PointStatusTransition (pointid, timeref, old_state, new_state) VALUES
('CHG-1008', '2025-12-16 12:25:00', 'available', 'reserved'),
('CHG-1008', '2025-12-16 12:30:00', 'reserved', 'charging'),
('CHG-1008', '2025-12-16 14:07:00', 'charging', 'available'),
('CHG-1001', '2026-01-05 18:23:00', 'available', 'reserved'),
('CHG-1001', '2026-01-05 18:33:00', 'reserved', 'offline');

-- ChargingEvent (sessions list)
INSERT INTO ChargingEvent (pointid, starttime, endtime, startsoc, endsoc, totalkwh, kwhprice, amount) VALUES
('CHG-1008', '2025-12-16 12:30:00', '2025-12-16 14:07:00', 37, 74, 40.882, 0.421, 16.77),
('CHG-1000', '2026-01-03 12:20:00', '2026-01-03 12:49:00', 30, 71, 79.216, 0.446, 36.19),
('CHG-1006', '2025-12-29 13:57:00', '2025-12-29 15:52:00', 47, 91, 7.358, 0.473, 3.71);

COMMIT;
SET FOREIGN_KEY_CHECKS=1;
