// main.dart
// ignore_for_file: library_private_types_in_public_api

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:intl/intl.dart';

// Helper para formatear moneda en Guaraní paraguayo
String formatPYG(double amount) {
  final formatter = NumberFormat.currency(
    locale: 'es_PY',
    name: 'PYG',
    symbol: 'Gs. ',
    decimalDigits: 0,
  );
  return formatter.format(amount);
}

void main() {
  runApp(VentasApp());
}

class VentasApp extends StatelessWidget {
  const VentasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Seguimiento de Ventas',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
      ),
      home: AuthWrapper(),
      debugShowCheckedModeBanner: false,
    );
  }
}

// Modelos de datos
class Usuario {
  final String id;
  final String nombre;
  final String email;
  final String password;

  Usuario({
    required this.id,
    required this.nombre,
    required this.email,
    required this.password,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'email': email,
    'password': password,
  };

  static Usuario fromJson(Map<String, dynamic> json) => Usuario(
    id: json['id'],
    nombre: json['nombre'],
    email: json['email'],
    password: json['password'],
  );
}

class Producto {
  final String id;
  final String nombre;
  final String codigo;
  final double precio;
  final String vendedorId;
  final String? compradorNombre;
  final bool vendido;
  final DateTime fechaCreacion;
  final DateTime? fechaVenta;

  Producto({
    required this.id,
    required this.nombre,
    required this.codigo,
    required this.precio,
    required this.vendedorId,
    this.compradorNombre,
    this.vendido = false,
    required this.fechaCreacion,
    this.fechaVenta,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'codigo': codigo,
    'precio': precio,
    'vendedorId': vendedorId,
    'compradorNombre': compradorNombre,
    'vendido': vendido,
    'fechaCreacion': fechaCreacion.toIso8601String(),
    'fechaVenta': fechaVenta?.toIso8601String(),
  };

  static Producto fromJson(Map<String, dynamic> json) => Producto(
    id: json['id'],
    nombre: json['nombre'],
    codigo: json['codigo'],
    precio: json['precio'].toDouble(),
    vendedorId: json['vendedorId'],
    compradorNombre: json['compradorNombre'],
    vendido: json['vendido'] ?? false,
    fechaCreacion: DateTime.parse(json['fechaCreacion']),
    fechaVenta: json['fechaVenta'] != null ? DateTime.parse(json['fechaVenta']) : null,
  );

  Producto copyWith({
    String? compradorNombre,
    bool? vendido,
    DateTime? fechaVenta,
  }) {
    return Producto(
      id: id,
      nombre: nombre,
      codigo: codigo,
      precio: precio,
      vendedorId: vendedorId,
      compradorNombre: compradorNombre ?? this.compradorNombre,
      vendido: vendido ?? this.vendido,
      fechaCreacion: fechaCreacion,
      fechaVenta: fechaVenta ?? this.fechaVenta,
    );
  }
}

// Servicio de datos
class DataService {
  static const String _usersKey = 'usuarios';
  static const String _productsKey = 'productos';
  static const String _currentUserKey = 'usuario_actual';

  // Usuarios
  Future<List<Usuario>> getUsuarios() async {
    final prefs = await SharedPreferences.getInstance();
    final usuariosJson = prefs.getStringList(_usersKey) ?? [];
    return usuariosJson.map((json) => Usuario.fromJson(jsonDecode(json))).toList();
  }

  Future<void> guardarUsuario(Usuario usuario) async {
    final usuarios = await getUsuarios();
    // Normalizar email y contraseña antes de guardar para evitar problemas de coincidencia
    final usuarioNormalizado = Usuario(
      id: usuario.id,
      nombre: usuario.nombre,
      email: usuario.email.trim().toLowerCase(),
      password: usuario.password.trim(),
    );
    usuarios.add(usuarioNormalizado);
    await _guardarUsuarios(usuarios);
  }

  Future<void> _guardarUsuarios(List<Usuario> usuarios) async {
    final prefs = await SharedPreferences.getInstance();
    final usuariosJson = usuarios.map((u) => jsonEncode(u.toJson())).toList();
    await prefs.setStringList(_usersKey, usuariosJson);
  }

  Future<Usuario?> login(String email, String password) async {
    final usuarios = await getUsuarios();
    final normalizedEmail = email.trim().toLowerCase();
    final normalizedPassword = password.trim();
    try {
      final usuario = usuarios.firstWhere(
        (u) => u.email.trim().toLowerCase() == normalizedEmail &&
               u.password.trim() == normalizedPassword,
      );
      await _setCurrentUser(usuario);
      return usuario;
    } catch (e) {
      return null;
    }
  }

  Future<void> _setCurrentUser(Usuario usuario) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currentUserKey, jsonEncode(usuario.toJson()));
  }

  Future<Usuario?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString(_currentUserKey);
    if (userJson != null) {
      return Usuario.fromJson(jsonDecode(userJson));
    }
    return null;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_currentUserKey);
  }

  // Productos
  Future<List<Producto>> getProductos() async {
    final prefs = await SharedPreferences.getInstance();
    final productosJson = prefs.getStringList(_productsKey) ?? [];
    return productosJson.map((json) => Producto.fromJson(jsonDecode(json))).toList();
  }

  Future<List<Producto>> getProductosPorVendedor(String vendedorId) async {
    final productos = await getProductos();
    return productos.where((p) => p.vendedorId == vendedorId).toList();
  }

  Future<void> guardarProducto(Producto producto) async {
    final productos = await getProductos();
    productos.add(producto);
    await _guardarProductos(productos);
  }

  Future<void> actualizarProducto(Producto productoActualizado) async {
    final productos = await getProductos();
    final index = productos.indexWhere((p) => p.id == productoActualizado.id);
    if (index != -1) {
      productos[index] = productoActualizado;
      await _guardarProductos(productos);
    }
  }

  Future<void> _guardarProductos(List<Producto> productos) async {
    final prefs = await SharedPreferences.getInstance();
    final productosJson = productos.map((p) => jsonEncode(p.toJson())).toList();
    await prefs.setStringList(_productsKey, productosJson);
  }
}

// Wrapper de autenticación
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  _AuthWrapperState createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isLoggedIn = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    final dataService = DataService();
    final currentUser = await dataService.getCurrentUser();
    setState(() {
      _isLoggedIn = currentUser != null;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    
    return _isLoggedIn ? DashboardScreen() : LoginScreen();
  }
}

// Pantalla de Login
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  _LoginScreenState createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _dataService = DataService();
  bool _isLoading = false;

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final usuario = await _dataService.login(
      _emailController.text.trim(),
      _passwordController.text,
    );

    setState(() => _isLoading = false);

    if (!mounted) return;

    if (usuario != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => DashboardScreen()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Credenciales incorrectas')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Iniciar Sesión')),
      body: Padding(
        padding: EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.store, size: 80, color: Colors.blue),
              SizedBox(height: 32),
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value?.isEmpty ?? true) return 'Ingresa tu email';
                  if (!value!.contains('@')) return 'Email inválido';
                  return null;
                },
              ),
              SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                validator: (value) {
                  if (value?.isEmpty ?? true) return 'Ingresa tu contraseña';
                  return null;
                },
              ),
              SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _login,
                  child: _isLoading 
                    ? CircularProgressIndicator(color: Colors.white)
                    : Text('Iniciar Sesión'),
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => RegisterScreen()),
                  );
                },
                child: Text('¿No tienes cuenta? Regístrate'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Pantalla de Registro
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  _RegisterScreenState createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _dataService = DataService();
  bool _isLoading = false;

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final usuario = Usuario(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      nombre: _nombreController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    await _dataService.guardarUsuario(usuario);
    
    setState(() => _isLoading = false);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Usuario registrado exitosamente')),
    );

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Registro')),
      body: Padding(
        padding: EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _nombreController,
                decoration: InputDecoration(
                  labelText: 'Nombre completo',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value?.isEmpty ?? true) return 'Ingresa tu nombre';
                  return null;
                },
              ),
              SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value?.isEmpty ?? true) return 'Ingresa tu email';
                  if (!value!.contains('@')) return 'Email inválido';
                  return null;
                },
              ),
              SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
                validator: (value) {
                  if (value?.isEmpty ?? true) return 'Ingresa tu contraseña';
                  if (value!.length < 6) return 'Mínimo 6 caracteres';
                  return null;
                },
              ),
              SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _register,
                  child: _isLoading 
                    ? CircularProgressIndicator(color: Colors.white)
                    : Text('Registrarse'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Dashboard principal
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  Usuario? _currentUser;
  final _dataService = DataService();

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final user = await _dataService.getCurrentUser();
    setState(() => _currentUser = user);
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final screens = [
      ResumenScreen(usuario: _currentUser!),
      ProductosScreen(usuario: _currentUser!),
      VentasScreen(usuario: _currentUser!),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('Hola, ${_currentUser!.nombre}'),
        actions: [
          IconButton(
            icon: Icon(Icons.logout),
            onPressed: () async {
              await _dataService.logout();
              if (!mounted) return;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => LoginScreen()),
              );
            },
          ),
        ],
      ),
      body: screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        items: [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Resumen'),
          BottomNavigationBarItem(icon: Icon(Icons.inventory), label: 'Productos'),
          BottomNavigationBarItem(icon: Icon(Icons.shopping_cart), label: 'Ventas'),
        ],
      ),
    );
  }
}

// Pantalla de resumen
class ResumenScreen extends StatefulWidget {
  final Usuario usuario;

  const ResumenScreen({super.key, required this.usuario});

  @override
  _ResumenScreenState createState() => _ResumenScreenState();
}

class _ResumenScreenState extends State<ResumenScreen> {
  List<Producto> _productos = [];
  final _dataService = DataService();

  @override
  void initState() {
    super.initState();
    _loadProductos();
  }

  Future<void> _loadProductos() async {
    final productos = await _dataService.getProductosPorVendedor(widget.usuario.id);
    setState(() => _productos = productos);
  }

  @override
  Widget build(BuildContext context) {
    final productosVendidos = _productos.where((p) => p.vendido).toList();
    final totalVentas = productosVendidos.fold<double>(0, (sum, p) => sum + p.precio);
    final inventarioDisponible = _productos.where((p) => !p.vendido).length;

    return RefreshIndicator(
      onRefresh: _loadProductos,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Resumen de Ventas',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Total Productos',
                    _productos.length.toString(),
                    Icons.inventory_2,
                    Colors.blue,
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    'Productos Vendidos',
                    productosVendidos.length.toString(),
                    Icons.check_circle,
                    Colors.green,
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Inventario Disponible',
                    inventarioDisponible.toString(),
                    Icons.store,
                    Colors.orange,
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    'Total Recaudado',
                    formatPYG(totalVentas),
                    Icons.attach_money,
                    Colors.purple,
                  ),
                ),
              ],
            ),
            SizedBox(height: 32),
            Text(
              'Últimas Ventas',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: 16),
            ...productosVendidos.take(5).map((producto) => Card(
              child: ListTile(
                leading: Icon(Icons.check_circle, color: Colors.green),
                title: Text(producto.nombre),
                subtitle: Text('Comprador: ${producto.compradorNombre}'),
                trailing: Text('\$${producto.precio.toStringAsFixed(2)}'),
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, size: 32, color: color),
            SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            Text(title, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

// Pantalla de productos
class ProductosScreen extends StatefulWidget {
  final Usuario usuario;

  const ProductosScreen({super.key, required this.usuario});

  @override
  _ProductosScreenState createState() => _ProductosScreenState();
}

class _ProductosScreenState extends State<ProductosScreen> {
  List<Producto> _productos = [];
  final _dataService = DataService();

  @override
  void initState() {
    super.initState();
    _loadProductos();
  }

  Future<void> _loadProductos() async {
    final productos = await _dataService.getProductosPorVendedor(widget.usuario.id);
    setState(() => _productos = productos);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadProductos,
        child: _productos.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inventory, size: 80, color: Colors.grey),
                  Text('No tienes productos registrados'),
                  SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _showAddProductDialog(),
                    child: Text('Agregar Primer Producto'),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: _productos.length,
              itemBuilder: (context, index) {
                final producto = _productos[index];
                return Card(
                  margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: producto.vendido ? Colors.green : Colors.orange,
                      child: Icon(
                        producto.vendido ? Icons.check : Icons.inventory_2,
                        color: Colors.white,
                      ),
                    ),
                    title: Text(producto.nombre),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Código: ${producto.codigo}'),
                        Text('Precio: ${formatPYG(producto.precio)}'),
                        if (producto.vendido && producto.compradorNombre != null)
                          Text('Comprador: ${producto.compradorNombre}'),
                      ],
                    ),
                    trailing: producto.vendido 
                      ? Chip(label: Text('Vendido'), backgroundColor: Colors.green[100])
                      : IconButton(
                          icon: Icon(Icons.sell),
                          onPressed: () => _showSellDialog(producto),
                        ),
                    isThreeLine: true,
                  ),
                );
              },
            ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddProductDialog,
        child: Icon(Icons.add),
      ),
    );
  }

  void _showAddProductDialog() {
    showDialog(
      context: context,
      builder: (context) => AddProductDialog(
        vendedorId: widget.usuario.id,
        vendedorNombre: widget.usuario.nombre,
        onProductAdded: _loadProductos,
      ),
    );
  }

  void _showSellDialog(Producto producto) {
    showDialog(
      context: context,
      builder: (context) => SellProductDialog(
        producto: producto,
        onProductSold: _loadProductos,
      ),
    );
  }
}

// Diálogo para agregar producto
class AddProductDialog extends StatefulWidget {
  final String vendedorId;
  final String vendedorNombre;
  final VoidCallback onProductAdded;

  const AddProductDialog({super.key, 
    required this.vendedorId,
    required this.vendedorNombre,
    required this.onProductAdded,
  });

  @override
  _AddProductDialogState createState() => _AddProductDialogState();
}

class _AddProductDialogState extends State<AddProductDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _codigoController = TextEditingController();
  final _precioController = TextEditingController();
  final _dataService = DataService();

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;

    final producto = Producto(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      nombre: _nombreController.text.trim(),
      codigo: _codigoController.text.trim(),
      precio: double.parse(_precioController.text),
      vendedorId: widget.vendedorId,
      fechaCreacion: DateTime.now(),
    );

    await _dataService.guardarProducto(producto);
    widget.onProductAdded();
    if (!mounted) return;

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Producto agregado exitosamente')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Agregar Producto'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nombreController,
              decoration: InputDecoration(labelText: 'Nombre del Producto'),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'Ingresa el nombre';
                return null;
              },
            ),
            TextFormField(
              controller: _codigoController,
              decoration: InputDecoration(labelText: 'Código del Producto'),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'Ingresa el código';
                return null;
              },
            ),
            TextFormField(
              controller: _precioController,
              decoration: InputDecoration(labelText: 'Precio'),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value?.isEmpty ?? true) return 'Ingresa el precio';
                if (double.tryParse(value!) == null) return 'Precio inválido';
                return null;
              },
            ),
            SizedBox(height: 8),
            Text(
              'Vendedor: ${widget.vendedorNombre}',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _saveProduct,
          child: Text('Guardar'),
        ),
      ],
    );
  }
}

// Diálogo para vender producto
class SellProductDialog extends StatefulWidget {
  final Producto producto;
  final VoidCallback onProductSold;

  const SellProductDialog({super.key, 
    required this.producto,
    required this.onProductSold,
  });

  @override
  _SellProductDialogState createState() => _SellProductDialogState();
}

class _SellProductDialogState extends State<SellProductDialog> {
  final _formKey = GlobalKey<FormState>();
  final _compradorController = TextEditingController();
  final _dataService = DataService();

  Future<void> _sellProduct() async {
    if (!_formKey.currentState!.validate()) return;

    final productoVendido = widget.producto.copyWith(
      compradorNombre: _compradorController.text.trim(),
      vendido: true,
      fechaVenta: DateTime.now(),
    );

    await _dataService.actualizarProducto(productoVendido);
    widget.onProductSold();
    if (!mounted) return;

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Producto vendido exitosamente')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Vender Producto'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Producto: ${widget.producto.nombre}'),
            Text('Precio: ${formatPYG(widget.producto.precio)}'),
            SizedBox(height: 16),
            TextFormField(
              controller: _compradorController,
              decoration: InputDecoration(labelText: 'Nombre del Comprador'),
              validator: (value) {
                if (value?.isEmpty ?? true) return 'Ingresa el nombre del comprador';
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: _sellProduct,
          child: Text('Vender'),
        ),
      ],
    );
  }
}

// Pantalla de ventas
class VentasScreen extends StatefulWidget {
  final Usuario usuario;

  const VentasScreen({super.key, required this.usuario});

  @override
  _VentasScreenState createState() => _VentasScreenState();
}

class _VentasScreenState extends State<VentasScreen> {
  List<Producto> _ventasRealizadas = [];
  final _dataService = DataService();

  @override
  void initState() {
    super.initState();
    _loadVentas();
  }

  Future<void> _loadVentas() async {
    final productos = await _dataService.getProductosPorVendedor(widget.usuario.id);
    final ventas = productos.where((p) => p.vendido).toList();
    ventas.sort((a, b) => (b.fechaVenta ?? DateTime.now()).compareTo(a.fechaVenta ?? DateTime.now()));
    setState(() => _ventasRealizadas = ventas);
  }

  @override
  Widget build(BuildContext context) {
    final totalRecaudado = _ventasRealizadas.fold<double>(0, (sum, p) => sum + p.precio);
    return RefreshIndicator(
      onRefresh: _loadVentas,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            margin: EdgeInsets.all(16),
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.green),
            ),
            child: Column(
              children: [
                Icon(Icons.attach_money, size: 48, color: Colors.green),
                SizedBox(height: 8),
                Text(
                  'Total Recaudado',
                  style: TextStyle(fontSize: 16, color: Colors.green[700]),
                ),
                Text(
                  formatPYG(totalRecaudado),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.green[800],
                  ),
                ),
                Text(
                  '${_ventasRealizadas.length} ventas realizadas',
                  style: TextStyle(color: Colors.green[600]),
                ),
              ],
            ),
          ),
          Expanded(
            child: _ventasRealizadas.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shopping_cart_outlined, size: 80, color: Colors.grey),
                      Text('No has realizado ventas aún'),
                      SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (context) => DashboardScreen()),
                        ),
                        child: Text('Ir a Productos'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _ventasRealizadas.length,
                  itemBuilder: (context, index) {
                    final venta = _ventasRealizadas[index];
                    return Card(
                      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.green,
                          child: Icon(Icons.check, color: Colors.white),
                        ),
                        title: Text(venta.nombre),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Código: ${venta.codigo}'),
                            Text('Comprador: ${venta.compradorNombre}'),
                            if (venta.fechaVenta != null)
                              Text('Fecha: ${_formatDate(venta.fechaVenta!)}'),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              formatPYG(venta.precio),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.green[700],
                              ),
                            ),
                          ],
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }
}