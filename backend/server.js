const express = require('express');
const cors = require('cors');

const app = express();
const PORT = 3000;

// Enable CORS so the browser frontend can communicate with this API
app.use(cors());

// Parse incoming requests with JSON payloads
app.use(express.json());

// In-memory data store with initial sample products
let products = [
    { id: 1, name: "Coffee Mug", price: 12.99, stock: 25 },
    { id: 2, name: "T-Shirt", price: 19.99, stock: 50 },
    { id: 3, name: "Notebook", price: 6.50, stock: 100 }
];

// Helper: validate product payload
function validateProductData(name, price, stock) {
    if (!name || typeof name !== 'string' || name.trim() === '') {
        return 'Product name is required.';
    }
    const parsedPrice = Number(price);
    if (price === undefined || isNaN(parsedPrice) || parsedPrice < 0) {
        return 'Price must be a non-negative number.';
    }
    const parsedStock = Number(stock);
    if (stock === undefined || !Number.isInteger(parsedStock) || parsedStock < 0) {
        return 'Stock must be a non-negative whole number.';
    }
    return null;
}

// -------------------------------------------------------------------
// REST API Endpoints
// -------------------------------------------------------------------

// GET /api/products - Retrieve all products
app.get('/api/products', (req, res) => {
    res.json(products);
});

// POST /api/products - Create a new product
app.post('/api/products', (req, res) => {
    const { name, price, stock } = req.body;

    const validationError = validateProductData(name, price, stock);
    if (validationError) {
        return res.status(400).json({ error: validationError });
    }

    const newProduct = {
        id: Date.now(), // Unique ID using timestamp
        name: name.trim(),
        price: Number(price),
        stock: Number(stock)
    };

    products.push(newProduct);
    res.status(201).json(newProduct);
});

// PUT /api/products/:id - Update an existing product
app.put('/api/products/:id', (req, res) => {
    const productId = parseInt(req.params.id, 10);
    if (isNaN(productId)) {
        return res.status(400).json({ error: 'Invalid product ID format.' });
    }

    const index = products.findIndex(p => p.id === productId);
    if (index === -1) {
        return res.status(404).json({ error: 'Product not found.' });
    }

    const { name, price, stock } = req.body;
    const validationError = validateProductData(name, price, stock);
    if (validationError) {
        return res.status(400).json({ error: validationError });
    }

    products[index] = {
        id: productId,
        name: name.trim(),
        price: Number(price),
        stock: Number(stock)
    };

    res.json(products[index]);
});

// DELETE /api/products/:id - Delete a product
app.delete('/api/products/:id', (req, res) => {
    const productId = parseInt(req.params.id, 10);
    if (isNaN(productId)) {
        return res.status(400).json({ error: 'Invalid product ID format.' });
    }

    const index = products.findIndex(p => p.id === productId);
    if (index === -1) {
        return res.status(404).json({ error: 'Product not found.' });
    }

    const deletedProduct = products.splice(index, 1)[0];
    res.json({ message: 'Product deleted successfully', product: deletedProduct });
});

// Start listening for incoming network requests
app.listen(PORT, () => {
    console.log(`MiniShop backend server running at http://localhost:${PORT}`);
});