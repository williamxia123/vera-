const express = require('express');
const cors = require('cors');
const fs = require('fs');
const path = require('path');

const app = express();
const PORT = process.env.PORT || 3000;
const DATA_FILE = path.join(__dirname, 'data.json');

// Middleware
app.use(cors());
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));

// Helper functions
function readData() {
  if (fs.existsSync(DATA_FILE)) {
    return JSON.parse(fs.readFileSync(DATA_FILE, 'utf8'));
  }
  return initDefaultData();
}

function saveData(data) {
  fs.writeFileSync(DATA_FILE, JSON.stringify(data, null, 2));
}

function generateId(prefix) {
  return prefix + Date.now().toString(36) + Math.random().toString(36).substr(2, 6);
}

function initDefaultData() {
  const data = {
    products: [],
    orders: [],
    users: [],
    messages: [],
    banners: []
  };
  saveData(data);
  return data;
}

// Ensure data file exists
if (!fs.existsSync(DATA_FILE)) {
  initDefaultData();
}

// API Routes

// Stats
app.get('/api/stats', (req, res) => {
  const data = readData();
  const unread = data.messages.filter(m => m.isRead === 0);
  const totalSales = data.orders.reduce((sum, o) => sum + o.totalPrice, 0);
  const today = new Date().toISOString().split('T')[0];
  const todayOrders = data.orders.filter(o => o.createdAt.startsWith(today)).length;
  
  res.json({
    success: true,
    data: {
      productCount: data.products.length,
      orderCount: data.orders.length,
      userCount: data.users.length,
      unreadCount: unread.length,
      totalSales,
      todayOrders
    }
  });
});

// Products
app.get('/api/products', (req, res) => {
  const data = readData();
  res.json({ success: true, data: data.products });
});

app.get('/api/products/:id', (req, res) => {
  const data = readData();
  const product = data.products.find(p => p.id === req.params.id);
  if (product) {
    res.json({ success: true, data: product });
  } else {
    res.status(404).json({ success: false, message: 'Not found' });
  }
});

app.post('/api/products', (req, res) => {
  const data = readData();
  const body = req.body;
  
  const newProduct = {
    id: generateId('p'),
    name: body.name,
    price: body.price,
    originalPrice: body.originalPrice || null,
    images: body.images || [],
    category: body.category || 'Dancewear',
    categoryId: body.categoryId || 1,
    gender: body.gender,
    subCategoryId: body.subCategoryId || 1,
    tags: body.tags || ['New'],
    sales: 0,
    rating: 5.0,
    description: body.description || '',
    specs: body.specs || [],
    materials: body.materials || '',
    status: 1,
    createdAt: new Date().toISOString()
  };
  
  data.products.unshift(newProduct);
  saveData(data);
  res.json({ success: true, message: 'Created', id: newProduct.id });
});

app.put('/api/products/:id', (req, res) => {
  const data = readData();
  const index = data.products.findIndex(p => p.id === req.params.id);
  
  if (index !== -1) {
    const body = req.body;
    data.products[index] = {
      ...data.products[index],
      name: body.name,
      price: body.price,
      originalPrice: body.originalPrice || null,
      gender: body.gender,
      subCategoryId: body.subCategoryId || 1,
      description: body.description || '',
      images: body.images || [],
      specs: body.specs || [],
      materials: body.materials || ''
    };
    saveData(data);
    res.json({ success: true, message: 'Updated' });
  } else {
    res.status(404).json({ success: false, message: 'Not found' });
  }
});

app.delete('/api/products/:id', (req, res) => {
  const data = readData();
  data.products = data.products.filter(p => p.id !== req.params.id);
  saveData(data);
  res.json({ success: true, message: 'Deleted' });
});

// Orders
app.get('/api/orders', (req, res) => {
  const data = readData();
  res.json({ success: true, data: data.orders });
});

app.get('/api/orders/:id', (req, res) => {
  const data = readData();
  const order = data.orders.find(o => o.id === req.params.id);
  if (order) {
    res.json({ success: true, data: order });
  } else {
    res.status(404).json({ success: false, message: 'Not found' });
  }
});

app.put('/api/orders/:id/status', (req, res) => {
  const data = readData();
  const order = data.orders.find(o => o.id === req.params.id);
  
  if (order) {
    order.status = req.body.status;
    saveData(data);
    res.json({ success: true, message: 'Status updated' });
  } else {
    res.status(404).json({ success: false, message: 'Not found' });
  }
});

// Users
app.get('/api/users', (req, res) => {
  const data = readData();
  res.json({ success: true, data: data.users });
});

// Messages
app.get('/api/messages', (req, res) => {
  const data = readData();
  res.json({ success: true, data: data.messages });
});

app.get('/api/messages/unread', (req, res) => {
  const data = readData();
  const unread = data.messages.filter(m => m.isRead === 0);
  res.json({ success: true, data: unread });
});

app.post('/api/messages', (req, res) => {
  const data = readData();
  const body = req.body;
  
  const newMessage = {
    id: generateId('m'),
    userId: body.userId || 'guest',
    userName: body.userName,
    content: body.content,
    type: body.type || 1,
    isRead: 0,
    reply: '',
    createdAt: new Date().toISOString()
  };
  
  data.messages.unshift(newMessage);
  saveData(data);
  res.json({ success: true, message: 'Sent', id: newMessage.id });
});

app.put('/api/messages/:id/reply', (req, res) => {
  const data = readData();
  const message = data.messages.find(m => m.id === req.params.id);
  
  if (message) {
    message.reply = req.body.reply;
    message.isRead = 1;
    saveData(data);
    res.json({ success: true, message: 'Replied' });
  } else {
    res.status(404).json({ success: false, message: 'Not found' });
  }
});

app.put('/api/messages/:id/read', (req, res) => {
  const data = readData();
  const message = data.messages.find(m => m.id === req.params.id);
  
  if (message) {
    message.isRead = 1;
    saveData(data);
    res.json({ success: true, message: 'Marked as read' });
  } else {
    res.status(404).json({ success: false, message: 'Not found' });
  }
});

// Banners
app.get('/api/banners', (req, res) => {
  const data = readData();
  res.json({ success: true, data: data.banners });
});

// Start server
app.listen(PORT, () => {
  console.log(`VERA Admin running on port ${PORT}`);
});
