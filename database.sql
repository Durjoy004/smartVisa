-- ১. পুরনো ডাটাবেস থাকলে ডিলিট করে নতুন তৈরি করা
--
DROP DATABASE IF EXISTS smartvisa_final_db;
CREATE DATABASE smartvisa_final_db;
USE smartvisa_final_db;

-- --------------------------------------------------------

--
-- ২. টেবিল স্ট্রাকচার: Applicants (আবেদনকারী)
--
CREATE TABLE applicants (
    applicant_id INT AUTO_INCREMENT PRIMARY KEY,
    full_name VARCHAR(100),
    passport_no VARCHAR(50) UNIQUE,
    dob DATE,
    nationality VARCHAR(50)
);

--
-- ৩. টেবিল স্ট্রাকচার: Financial Records (ব্যাংকের তথ্য)
--
CREATE TABLE financial_records (
    passport_no VARCHAR(50),
    account_balance DECIMAL(15,2),
    avg_monthly_income DECIMAL(15,2),
    has_loan_default BOOLEAN DEFAULT FALSE
);

--
-- ৪. টেবিল স্ট্রাকচার: Travel History (ভ্রমণ ইতিহাস)
--
CREATE TABLE travel_history (
    record_id INT AUTO_INCREMENT PRIMARY KEY,
    passport_no VARCHAR(50),
    country VARCHAR(50),
    entry_date DATE,
    status VARCHAR(20) -- Example: 'On-Time', 'Overstay'
);

--
-- ৫. টেবিল স্ট্রাকচার: Criminal Records (অপরাধ জগত)
--
CREATE TABLE criminal_records (
    passport_no VARCHAR(50),
    crime_type VARCHAR(100),
    severity INT
);

--
-- ৬. টেবিল স্ট্রাকচার: Applications (ভিসা আবেদন)
--
CREATE TABLE applications (
    app_id INT AUTO_INCREMENT PRIMARY KEY,
    passport_no VARCHAR(50),
    visa_type VARCHAR(50),
    status VARCHAR(50),
    risk_score INT,
    risk_level VARCHAR(20),
    remarks VARCHAR(255),
    applied_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

--
-- ৭. টেবিল স্ট্রাকচার: Audit Logs (রেকর্ড খাতা)
--
CREATE TABLE audit_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    app_id INT,
    action VARCHAR(255),
    log_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- --------------------------------------------------------

--
-- ৮. মক ডাটা ইনপুট (Dumping Data)
--

-- ধনী এবং ক্লিন রেকর্ড (A100)
INSERT INTO financial_records VALUES ('A100', 1000000.00, 80000.00, FALSE);

-- গরিব রেকর্ড (B200)
INSERT INTO financial_records VALUES ('B200', 20000.00, 15000.00, FALSE);

-- ক্রিমিনাল রেকর্ড (C300)
INSERT INTO criminal_records VALUES ('C300', 'Fraud', 9);
INSERT INTO financial_records VALUES ('C300', 500000.00, 50000.00, FALSE);

-- ওভারস্টে রেকর্ড (D400)
INSERT INTO travel_history (passport_no, country, status) VALUES ('D400', 'USA', 'Overstay');
INSERT INTO financial_records VALUES ('D400', 600000.00, 60000.00, FALSE);

-- --------------------------------------------------------

--
-- ৯. লজিক এবং ট্রিগার (The Brain of the System)
--

DELIMITER //

-- ট্রিগার ১: আবেদন করার আগেই চেক করা (Risk Calculation)
CREATE TRIGGER before_visa_check
BEFORE INSERT ON applications
FOR EACH ROW
BEGIN
    DECLARE v_risk_score INT DEFAULT 0;
    DECLARE v_crime_count INT DEFAULT 0;
    DECLARE v_overstay_count INT DEFAULT 0;
    DECLARE v_balance DECIMAL(15,2) DEFAULT 0;
    DECLARE v_remarks VARCHAR(255) DEFAULT '';
    
    -- ১. ক্রিমিনাল চেক
    SELECT COUNT(*) INTO v_crime_count FROM criminal_records WHERE passport_no = NEW.passport_no;
    IF v_crime_count > 0 THEN
        SET v_risk_score = v_risk_score + 100;
        SET v_remarks = CONCAT(v_remarks, '[Criminal Record] ');
    END IF;

    -- ২. ট্রাভেল হিস্ট্রি চেক
    SELECT COUNT(*) INTO v_overstay_count FROM travel_history WHERE passport_no = NEW.passport_no AND status != 'On-Time';
    IF v_overstay_count > 0 THEN
        SET v_risk_score = v_risk_score + 50;
        SET v_remarks = CONCAT(v_remarks, '[Travel Violation] ');
    END IF;

    -- ৩. ফিনান্সিয়াল চেক (ভিসার টাইপ অনুযায়ী)
    SELECT IFNULL(account_balance, 0) INTO v_balance FROM financial_records WHERE passport_no = NEW.passport_no LIMIT 1;

    -- বিজনেস ভিসার লজিক (৫ লাখ)
    IF NEW.visa_type = 'Business Visa' AND v_balance < 500000 THEN
        SET v_risk_score = v_risk_score + 40;
        SET v_remarks = CONCAT(v_remarks, '[Business Visa Low Funds] ');
        
    -- টুরিস্ট ভিসার লজিক (৫০ হাজার)
    ELSEIF NEW.visa_type = 'Tourist Visa' AND v_balance < 50000 THEN
        SET v_risk_score = v_risk_score + 30;
        SET v_remarks = CONCAT(v_remarks, '[Tourist Visa Low Funds] ');
    END IF;

    -- ৪. ফাইনাল সিদ্ধান্ত সেট করা
    SET NEW.risk_score = v_risk_score;
    SET NEW.remarks = v_remarks;

    IF v_risk_score >= 80 THEN
        SET NEW.risk_level = 'HIGH';
        SET NEW.status = 'REJECTED';
    ELSEIF v_risk_score >= 30 THEN
        SET NEW.risk_level = 'MEDIUM';
        SET NEW.status = 'FLAGGED (Review)';
    ELSE
        SET NEW.risk_level = 'LOW';
        SET NEW.status = 'APPROVED';
    END IF;
END;
//

-- ট্রিগার ২: অডিট লগে সেভ করা
CREATE TRIGGER after_visa_log
AFTER INSERT ON applications
FOR EACH ROW
BEGIN
    INSERT INTO audit_logs (app_id, action) 
    VALUES (NEW.app_id, CONCAT('Decision: ', NEW.status, '. Score: ', NEW.risk_score));
END;
//

DELIMITER ;