# MiniShop

A simple full-stack inventory management application.

## Features

* **Add products**: Input product name, price, and stock levels into inventory.
* **View products**: Display the full list of saved inventory items.
* **Edit products**: Modify existing product details with inline table editing.
* **Delete products**: Remove out-of-stock or obsolete products.
* **PostgreSQL database persistence**: Relational database storage with auto-created tables and seed data.
* **REST API**: Standardized JSON HTTP API endpoints for CRUD operations.
* **Node.js + Express backend**: Server runtime handling API routes, request validation, and database queries.

---

## Tech Stack

* **Frontend**: HTML5, CSS3, Vanilla JavaScript
* **Backend**: Node.js, Express
* **Database**: PostgreSQL
* **Version Control**: Git, GitHub

---

## Project Structure

```text
minishop/
├── backend/
│   ├── .env                 # Database credentials (git-ignored)
│   ├── package.json         # Node.js dependencies and scripts
│   └── server.js            # Express server and database queries
├── app.js                   # Frontend application logic and API client
├── index.html               # Main user interface template
├── Style.css                # Application styling
└── README.md                # Project documentation

```

---

## Environment Variables

Create a `.env` file inside the `backend/` directory with the following configuration keys:

```env
DB_HOST=localhost
DB_PORT=5432
DB_NAME=minishop
DB_USER=postgres
DB_PASSWORD=YOUR_POSTGRES_PASSWORD
PORT=3000

```

> **Security Note**: Never commit the `.env` file or actual production database passwords to version control. Always list `.env` in your `.gitignore` file.

---

## Setup & Installation

### Prerequisites

1. **Node.js** (v14+ recommended)
2. **PostgreSQL** installed and running on your system

### 1. Database Configuration

Open your terminal or PostgreSQL CLI (`psql`) and create the `minishop` database:

```sql
CREATE DATABASE minishop;

```

### 2. Backend Setup

Navigate to the `backend` directory, create your environment configuration file, install dependencies, and start the server:

```bash
cd backend
npm install

```

Configure your `backend/.env` file with your PostgreSQL password as shown in the **Environment Variables** section.

Start the backend server:

```bash
npm start

```

The Express server will initialize the `products` table if it does not exist, insert initial sample seed data if empty, and listen on `http://localhost:3000`.

### 3. Frontend Setup

Open `index.html` directly in any standard web browser, or serve it using a local static file server.

---

## API Endpoints

| Method | Endpoint | Description |
| --- | --- | --- |
| `GET` | `/api/products` | Retrieve all inventory products sorted by ID ascending |
| `POST` | `/api/products` | Create a new product (`name`, `price`, `stock`) |
| `PUT` | `/api/products/:id` | Update an existing product by ID |
| `DELETE` | `/api/products/:id` | Delete a product by ID |

---

## Project Status

**Initial full-stack version completed.**