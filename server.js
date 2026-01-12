const express = require('express');
const mysql = require('mysql');
const cors = require('cors');
const bodyParser = require('body-parser');

const app = express();
app.use(cors());
app.use(bodyParser.json());

const db = mysql.createConnection({
    host: 'localhost', user: 'root', password: '', database: 'smartvisa_final_db'
});

db.connect(err => {
    if(err) console.log("DB Error. XAMPP On ase to?");
    else console.log("SmartVisa System Database Connected.");
});

// আবেদন সাবমিট করার API
app.post('/submit-visa', (req, res) => {
    const { fullName, passport, visaType } = req.body;
    
    // প্রথমে অ্যাপ্লিকেন্ট লিস্টে নাম সেভ হবে
    const sqlApplicant = "INSERT INTO applicants (full_name, passport_no) VALUES (?, ?) ON DUPLICATE KEY UPDATE full_name=full_name";
    
    db.query(sqlApplicant, [fullName, passport], (err) => {
        if(err) { return res.json({status: 'error', msg: err.message}); }

        // এরপর অ্যাপ্লিকেশন টেবিলে ঢুকবে (Trigger এখান থেকেই কাজ শুরু করবে)
        const sqlApp = "INSERT INTO applications (passport_no, visa_type) VALUES (?, ?)";
        db.query(sqlApp, [passport, visaType], (err, result) => {
            if(err) return res.json({status: 'error', msg: err.message});

            // ডাটাবেস প্রসেস করার পর রেজাল্ট সাথে সাথে নিয়ে আসা
            db.query("SELECT * FROM applications WHERE app_id = ?", [result.insertId], (err, rows) => {
                res.json({status: 'success', data: rows[0]});
            });
        });
    });
});

// অডিট লগ দেখার API
app.get('/audit-logs', (req, res) => {
    db.query("SELECT * FROM audit_logs ORDER BY log_id DESC LIMIT 20", (err, result) => {
        res.json(result);
    });
});

app.listen(3000, () => { console.log("Server running on port 3000"); });