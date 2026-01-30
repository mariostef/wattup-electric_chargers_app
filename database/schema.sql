CREATE DATABASE IF NOT EXISTS ev_charging_db;
USE ev_charging_db;

SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS History;
DROP TABLE IF EXISTS Rating;
DROP TABLE IF EXISTS Booking;
DROP TABLE IF EXISTS ChargingEvent;
DROP TABLE IF EXISTS PointStatusTransition;
DROP TABLE IF EXISTS ChargingSession;
DROP TABLE IF EXISTS Transaction;
DROP TABLE IF EXISTS Charger;
DROP TABLE IF EXISTS Station;
DROP TABLE IF EXISTS User;

SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE User (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    full_name VARCHAR(255) NULL,
    phone VARCHAR(20) NULL,
    role ENUM('client', 'admin') DEFAULT 'client'
);

CREATE TABLE Station (
    station_id INT PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    address VARCHAR(255) NULL,
    city VARCHAR(100) NULL,
    latitude DECIMAL(9,6) NOT NULL,
    longitude DECIMAL(9,6) NOT NULL,
    operator_name VARCHAR(255) NULL,
    status BOOLEAN DEFAULT TRUE
);

CREATE TABLE Charger (
    charger_id VARCHAR(50) PRIMARY KEY,
    provider_name VARCHAR(255) NULL,
    lon DECIMAL(9,6) NULL,
    lat DECIMAL(9,6) NULL,
    status ENUM('available','reserved','charging','offline','malfunction') NOT NULL DEFAULT 'available',
    cap INT NULL,
    kwh_price DECIMAL(10,2) NULL,
    reservation_end_time DATETIME NULL,
    station_id INT NULL,
    CONSTRAINT fk_charger_station
        FOREIGN KEY (station_id) REFERENCES Station(station_id)
        ON DELETE CASCADE
);

CREATE TABLE Transaction (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    session_id INT NULL,
    payment_method VARCHAR(50) NULL,
    amount DECIMAL(10,2) NULL,
    type VARCHAR(20) NULL,
    status VARCHAR(20) NULL,
    provider_reference VARCHAR(255) NULL,
    CONSTRAINT fk_transaction_user
        FOREIGN KEY (user_id) REFERENCES User(user_id)
);

CREATE TABLE ChargingSession (
    session_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    charger_id VARCHAR(50) NOT NULL,
    station_id INT NOT NULL,
    start_time DATETIME NOT NULL,
    end_time DATETIME NULL,
    duration_minutes INT NULL,
    energy_kwh DECIMAL(10,3) NULL,
    start_soc INT NULL,
    end_soc INT NULL,
    price_per_kwh DECIMAL(6,3) NULL,
    estimated_cost DECIMAL(10,2) NULL,
    final_cost DECIMAL(10,2) NULL,
    currency VARCHAR(10) DEFAULT 'EUR',
    transaction_id INT NULL,
    status VARCHAR(20) NOT NULL,
    stop_reason VARCHAR(50) NULL,
    CONSTRAINT fk_session_user
        FOREIGN KEY (user_id) REFERENCES User(user_id),
    CONSTRAINT fk_session_charger
        FOREIGN KEY (charger_id) REFERENCES Charger(charger_id),
    CONSTRAINT fk_session_station
        FOREIGN KEY (station_id) REFERENCES Station(station_id),
    CONSTRAINT fk_session_transaction
        FOREIGN KEY (transaction_id) REFERENCES Transaction(transaction_id)
);

ALTER TABLE Transaction
ADD CONSTRAINT fk_transaction_session
FOREIGN KEY (session_id) REFERENCES ChargingSession(session_id);

CREATE TABLE IF NOT EXISTS PointStatusTransition (
  transition_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  pointid VARCHAR(50) NOT NULL,
  timeref DATETIME NOT NULL,
  old_state ENUM('available','reserved','charging','offline','malfunction') NOT NULL,
  new_state ENUM('available','reserved','charging','offline','malfunction') NOT NULL,
  INDEX idx_pointid_time (pointid, timeref),
  CONSTRAINT fk_transition_point
    FOREIGN KEY (pointid) REFERENCES Charger(charger_id)
    ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS ChargingEvent (
  event_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  pointid VARCHAR(50) NOT NULL,
  starttime DATETIME NOT NULL,
  endtime DATETIME NOT NULL,
  startsoc INT NOT NULL,
  endsoc INT NOT NULL,
  totalkwh DECIMAL(12,3) NOT NULL,
  kwhprice DECIMAL(12,3) NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  INDEX idx_pointid_start (pointid, starttime),
  CONSTRAINT fk_event_point
    FOREIGN KEY (pointid) REFERENCES Charger(charger_id)
    ON DELETE CASCADE
);

CREATE TABLE History (
    history_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    session_id INT NOT NULL UNIQUE,
    started_at DATETIME NOT NULL,
    ended_at DATETIME NULL,
    duration_minutes INT NULL,
    station_name VARCHAR(255) NULL,
    charger_label VARCHAR(50) NULL,
    energy_kwh DECIMAL(10,3) NOT NULL,
    price_per_kwh DECIMAL(6,3) NOT NULL,
    total_cost DECIMAL(10,2) NOT NULL,
    result_status ENUM('completed', 'cancelled', 'failed') NOT NULL,
    stop_reason ENUM('user_stop', 'battery_full', 'system_stop', 'error') NULL,
    transaction_id INT NULL,
    payment_status ENUM('preauthorized', 'charged', 'refunded', 'failed') NULL,
    CONSTRAINT fk_history_user
        FOREIGN KEY (user_id) REFERENCES User(user_id),
    CONSTRAINT fk_history_session
        FOREIGN KEY (session_id) REFERENCES ChargingSession(session_id),
    CONSTRAINT fk_history_transaction
        FOREIGN KEY (transaction_id) REFERENCES Transaction(transaction_id)
);

CREATE TABLE Rating (
    rating_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    station_id INT NOT NULL,
    charger_id VARCHAR(50) NULL,
    rating INT NOT NULL,
    comment VARCHAR(500) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_rating_user
        FOREIGN KEY (user_id) REFERENCES User(user_id),
    CONSTRAINT fk_rating_station
        FOREIGN KEY (station_id) REFERENCES Station(station_id),
    CONSTRAINT fk_rating_charger
        FOREIGN KEY (charger_id) REFERENCES Charger(charger_id)
);

CREATE TABLE Booking (
    booking_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    station_id INT NOT NULL,
    charger_id VARCHAR(50) NOT NULL,
    start_time DATETIME NOT NULL,
    end_time DATETIME NOT NULL,
    status ENUM('booked', 'cancelled', 'completed', 'no_show') NOT NULL DEFAULT 'booked',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_booking_charger_time (charger_id, start_time, end_time),
    INDEX idx_booking_user_time (user_id, start_time),
    CONSTRAINT fk_booking_user
        FOREIGN KEY (user_id) REFERENCES User(user_id),
    CONSTRAINT fk_booking_station
        FOREIGN KEY (station_id) REFERENCES Station(station_id),
    CONSTRAINT fk_booking_charger
        FOREIGN KEY (charger_id) REFERENCES Charger(charger_id)
);
