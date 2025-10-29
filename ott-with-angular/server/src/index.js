require('dotenv').config();
const express = require('express');
const cors = require('cors');
const sequelize = require('./db');
const User = require('./models/user');

const authRoutes = require('./routes/auth');

const app = express();
app.use(cors());
app.use(express.json());

app.get('/test', (req, res) => {
  res.send("Test Route Working");
});

app.use('/api/auth', authRoutes);


// Test route
app.get('/', (req, res) => res.send("Backend is working ✅"));

// Start server & connect DB
const PORT = process.env.PORT || 4000;
(async () => {
  try {
    await sequelize.authenticate();
    console.log("✅ Connected to MySQL");

    await sequelize.sync(); // creates tables if not exist
    console.log("📚 Models Synced");

    app.listen(PORT, () => console.log(`🚀 Server running on port ${PORT}`));
  } catch (err) {
    console.error("❌ DB Connection Failed:", err);
  }
})();
