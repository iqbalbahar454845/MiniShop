require('dotenv').config();
const express = require('express');
const cors = require('cors');
const { Pool } = require('pg');

const app = express();
const PORT = process.env.PORT || 3000;

// PostgreSQL Connection Pool configuration using environment variables
const pool = new Pool({
    host: process.env.DB_HOST,
    port: process.env.DB_PORT,
    database: process.env.DB_NAME,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
});

// Test connection on startup
pool.connect((err, client, release) => {
    if (err) {
        console.error('Database connection error:', err.stack);
    } else {
        console.log('Connected to PostgreSQL database successfully.');
        release();
    }
});

// Middleware
app.use(cors());
app.use(express.json());

// Helper: Format database product row to ensure standard types
function formatProduct(row) {
    return {
        id: row.id,
        name: row.name,
        price: parseFloat(row.price),
        stock: parseInt(row.stock, 10)
    };
}

// Helper: Validate product input payload
function validateProductData(name, price, stock) {
    if (name === undefined || name === null || typeof name !== 'string' || name.trim() === '') {
        return 'Product name must be a non-empty string.';
    }
    
    const parsedPrice = Number(price);
    if (price === undefined || price === null || isNaN(parsedPrice) || parsedPrice < 0) {
        return 'Price must be a valid number greater than or equal to 0.';
    }

    const parsedStock = Number(stock);
    if (stock === undefined || stock === null || !Number.isInteger(parsedStock) || parsedStock < 0) {
        return 'Stock must be an integer greater than or equal to 0.';
    }

    return null;
}

// Helper: Validate and parse route parameter ID
function parseValidId(idParam) {
    const id = parseInt(idParam, 10);
    if (isNaN(id) || id <= 0) {
        return null;
    }
    return id;
}

// Auto-create table and seed initial data if empty
async function initDb() {
    try {
        await pool.query(`
            CREATE TABLE IF NOT EXISTS products (
                id SERIAL PRIMARY KEY,
                name VARCHAR(255) NOT NULL,
                price NUMERIC(10, 2) NOT NULL,
                stock INTEGER NOT NULL
            );
        `);

        const countResult = await pool.query('SELECT COUNT(*) FROM products;');
        const count = parseInt(countResult.rows[0].count, 10);

        if (count === 0) {
            const seedQuery = `
                INSERT INTO products (name, price, stock) VALUES
                ($1, $2, $3),
                ($4, $5, $6),
                ($7, $8, $9);
            `;
            const seedValues = [
                'Coffee Mug', 12.99, 25,
                'T-Shirt', 19.99, 50,
                'Notebook', 6.50, 100
            ];
            await pool.query(seedQuery, seedValues);
            console.log('Initial sample products inserted into PostgreSQL database.');
        }
    } catch (err) {
        console.error('Error initializing database:', err);
    }
}

// -------------------------------------------------------------------
// REST API Endpoints
// -------------------------------------------------------------------

// GET /api/products - Read all products ordered by id ascending
app.get('/api/products', async (req, res) => {
    try {
        const result = await pool.query('SELECT * FROM products ORDER BY id ASC;');
        const products = result.rows.map(formatProduct);
        res.status(200).json(products);
    } catch (err) {
        console.error('Database query error on GET /api/products:', err);
        res.status(500).json({ error: 'Failed to retrieve products.' });
    }
});

// POST /api/products - Create a new product using parameterized query
app.post('/api/products', async (req, res) => {
    const { name, price, stock } = req.body;

    const validationError = validateProductData(name, price, stock);
    if (validationError) {
        return res.status(400).json({ error: validationError });
    }

    try {
        const query = `
            INSERT INTO products (name, price, stock)
            VALUES ($1, $2, $3)
            RETURNING *;
        `;
        const values = [name.trim(), Number(price), Number(stock)];
        const result = await pool.query(query, values);

        res.status(201).json(formatProduct(result.rows[0]));
    } catch (err) {
        console.error('Database insertion error on POST /api/products:', err);
        res.status(500).json({ error: 'Failed to create product.' });
    }
});

// PUT /api/products/:id - Update an existing product
app.put('/api/products/:id', async (req, res) => {
    const productId = parseValidId(req.params.id);
    if (!productId) {
        return res.status(400).json({ error: 'Invalid product ID.' });
    }

    const { name, price, stock } = req.body;
    const validationError = validateProductData(name, price, stock);
    if (validationError) {
        return res.status(400).json({ error: validationError });
    }

    try {
        const query = `
            UPDATE products
            SET name = $1, price = $2, stock = $3
            WHERE id = $4
            RETURNING *;
        `;
        const values = [name.trim(), Number(price), Number(stock), productId];
        const result = await pool.query(query, values);

        if (result.rows.length === 0) {
            return res.status(404).json({ error: 'Product not found.' });
        }

        res.status(200).json(formatProduct(result.rows[0]));
    } catch (err) {
        console.error(`Database update error on PUT /api/products/${req.params.id}:`, err);
        res.status(500).json({ error: 'Failed to update product.' });
    }
});

// DELETE /api/products/:id - Delete a product
app.delete('/api/products/:id', async (req, res) => {
    const productId = parseValidId(req.params.id);
    if (!productId) {
        return res.status(400).json({ error: 'Invalid product ID.' });
    }

    try {
        const query = 'DELETE FROM products WHERE id = $1 RETURNING *;';
        const result = await pool.query(query, [productId]);

        if (result.rows.length === 0) {
            return res.status(404).json({ error: 'Product not found.' });
        }

        res.status(200).json({
            message: 'Product deleted successfully',
            id: productId
        });
    } catch (err) {
        console.error(`Database deletion error on DELETE /api/products/${req.params.id}:`, err);
        res.status(500).json({ error: 'Failed to delete product.' });
    }
});

// Initialize DB table/seed data, then start server
initDb().then(() => {
    app.listen(PORT, () => {
        console.log(`MiniShop backend server running at http://localhost:${PORT}`);
    });
});