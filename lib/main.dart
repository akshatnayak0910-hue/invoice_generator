import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart' as pw;
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const InvoiceApp());
}

class InvoiceApp extends StatelessWidget {
  const InvoiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'InVoice Generator',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.deepPurple),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainNavigationScreen()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.deepPurple,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.receipt_long,
                size: 64,
                color: Colors.deepPurple,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'InVoice Generator',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '100% Offline & Professional PDF Export',
              style: TextStyle(
                fontSize: 14,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class UserSession {
  static Map<String, dynamic>? currentUser;
  static Uint8List? logoBytes;
  static bool get isLoggedIn => currentUser != null;

  static void loadLogoFromUser() {
    logoBytes = null;
    if (currentUser != null && currentUser?['business_logo'] != null) {
      try {
        String base64Str = currentUser!['business_logo'].toString().trim();
        if (base64Str.startsWith('data:image')) {
          base64Str = base64Str.split(',').last;
        }
        if (base64Str.isNotEmpty) {
          logoBytes = base64Decode(base64Str);
        }
      } catch (_) {
        logoBytes = null;
      }
    }
  }
}

class InvoiceItemModel {
  TextEditingController nameController = TextEditingController();
  TextEditingController hsnController = TextEditingController(text: '9983');
  TextEditingController qtyController = TextEditingController(text: '1');
  TextEditingController rateController = TextEditingController(text: '0');
  TextEditingController taxRateController = TextEditingController(text: '18');

  double get qty => double.tryParse(qtyController.text) ?? 1.0;
  double get unitRate => double.tryParse(rateController.text) ?? 0.0;
  double get taxPercent => double.tryParse(taxRateController.text) ?? 0.0;

  double get baseAmount => qty * unitRate;
  double get itemTax => (baseAmount * taxPercent) / 100;
  double get grandTotal => baseAmount + itemTax;
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  void _onAuthChanged() {
    setState(() {
      _currentIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      InvoiceFormScreen(onAuthChanged: _onAuthChanged),
      const InvoiceHistoryScreen(),
      ProfileScreen(onLogout: _onAuthChanged),
    ];

    return Scaffold(
      body: screens[_currentIndex],
      bottomNavigationBar: UserSession.isLoggedIn
          ? NavigationBar(
              selectedIndex: _currentIndex,
              onDestinationSelected: (index) => setState(() => _currentIndex = index),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.receipt_long),
                  label: 'Create Invoice',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history),
                  label: 'History',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person),
                  label: 'Profile',
                ),
              ],
            )
          : null,
    );
  }
}

class InvoiceFormScreen extends StatefulWidget {
  final VoidCallback onAuthChanged;
  const InvoiceFormScreen({super.key, required this.onAuthChanged});

  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _invoiceNoController = TextEditingController(text: 'INV-001');

  final _billedByNameController = TextEditingController();
  final _billedByEmailController = TextEditingController();
  final _billedByAddressController = TextEditingController();
  final _billedByPhoneController = TextEditingController();

  final _clientNameController = TextEditingController();
  final _clientPhoneController = TextEditingController();
  final _clientAddressController = TextEditingController();

  bool _isTaxEnabled = true;
  List<InvoiceItemModel> items = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _applyProfileIfLoggedIn();
    _fetchNextInvoiceNumber();
  }

  Future<void> _fetchNextInvoiceNumber() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? invoicesStr = prefs.getString('invoices');
      List<dynamic> invoices = invoicesStr != null ? jsonDecode(invoicesStr) : [];

      final userId = UserSession.currentUser?['user_id'];
      final userInvoices = invoices.where((inv) => inv['user_id'] == userId).toList();

      int nextNum = userInvoices.length + 1;
      String formattedNo = 'INV-${nextNum.toString().padLeft(3, '0')}';
      if (!mounted) return;
      setState(() {
        _invoiceNoController.text = formattedNo;
      });
    } catch (_) {}
  }

  void _applyProfileIfLoggedIn() {
    if (UserSession.isLoggedIn) {
      _billedByNameController.text = UserSession.currentUser?['business_name'] ?? '';
      _billedByEmailController.text = UserSession.currentUser?['email'] ?? '';
      _billedByAddressController.text = UserSession.currentUser?['address'] ?? '';
      _billedByPhoneController.text = UserSession.currentUser?['phone_number'] ?? '';
    }
  }

  Future<void> _pickLogoImage() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );

    if (result != null && result.files.single.bytes != null) {
      setState(() {
        UserSession.logoBytes = result.files.single.bytes;
      });
    }
  }

  double get subtotal => items.fold(0, (sum, i) => sum + i.baseAmount);
  double get totalTax => _isTaxEnabled ? items.fold(0, (sum, i) => sum + i.itemTax) : 0.0;
  double get grandTotal => subtotal + totalTax;

  void _showAuthDialog() {
    showDialog(
      context: context,
      builder: (_) => AuthDialog(onSuccess: () {
        setState(() {
          _applyProfileIfLoggedIn();
          widget.onAuthChanged();
          _fetchNextInvoiceNumber();
        });
      }),
    );
  }

  Future<Uint8List> _generatePdfBytes() async {
    final pdf = pw.Document();

    pw.MemoryImage? netLogo;
    if (UserSession.logoBytes != null) {
      netLogo = pw.MemoryImage(UserSession.logoBytes!);
    }

    final now = DateTime.now();
    final dateStr = "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}";

    pdf.addPage(
      pw.Page(
        pageFormat: pw.PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      if (netLogo != null) ...[
                        pw.Container(width: 45, height: 45, child: pw.Image(netLogo)),
                        pw.SizedBox(width: 10),
                      ],
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            _billedByNameController.text.isNotEmpty ? _billedByNameController.text.toUpperCase() : 'BUSINESS NAME',
                            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: pw.PdfColors.deepPurple),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text('Phone: ${_billedByPhoneController.text}', style: const pw.TextStyle(fontSize: 8, color: pw.PdfColors.grey700)),
                          pw.Text('Email: ${_billedByEmailController.text}', style: const pw.TextStyle(fontSize: 8, color: pw.PdfColors.grey700)),
                          pw.Text('Address: ${_billedByAddressController.text}', style: const pw.TextStyle(fontSize: 8, color: pw.PdfColors.grey700)),
                        ],
                      ),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: pw.PdfColors.deepPurple50,
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(_isTaxEnabled ? 'TAX INVOICE' : 'CASH BILL', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: pw.PdfColors.deepPurple)),
                        pw.SizedBox(height: 3),
                        pw.Text('Bill No. : ${_invoiceNoController.text}', style: const pw.TextStyle(fontSize: 8)),
                        pw.Text('Date     : $dateStr', style: const pw.TextStyle(fontSize: 8)),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
              pw.Divider(color: pw.PdfColors.deepPurple, thickness: 1.5),
              pw.SizedBox(height: 8),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: pw.PdfColors.grey400, width: 0.5),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Customer Name : ${_clientNameController.text.isNotEmpty ? _clientNameController.text : "Cash Customer"}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 2),
                        pw.Text('Address : ${_clientAddressController.text.isNotEmpty ? _clientAddressController.text : "N/A"}', style: const pw.TextStyle(fontSize: 8)),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Phone No. : ${_clientPhoneController.text}', style: const pw.TextStyle(fontSize: 9)),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Container(
                color: pw.PdfColors.deepPurple,
                padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
                child: pw.Row(
                  children: [
                    pw.Expanded(flex: 1, child: pw.Text('S.No.', style: pw.TextStyle(color: pw.PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold))),
                    pw.Expanded(flex: 4, child: pw.Text('Product / Service', style: pw.TextStyle(color: pw.PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold))),
                    if (_isTaxEnabled) pw.Expanded(flex: 2, child: pw.Text('HSN/SAC', style: pw.TextStyle(color: pw.PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold))),
                    pw.Expanded(flex: 1, child: pw.Text('Qty.', style: pw.TextStyle(color: pw.PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold))),
                    pw.Expanded(flex: 2, child: pw.Text('Rate (Rs)', style: pw.TextStyle(color: pw.PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold))),
                    if (_isTaxEnabled) pw.Expanded(flex: 2, child: pw.Text('Tax %', style: pw.TextStyle(color: pw.PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold))),
                    pw.Expanded(flex: 2, child: pw.Text('Total (Rs)', style: pw.TextStyle(color: pw.PdfColors.white, fontSize: 8, fontWeight: pw.FontWeight.bold))),
                  ],
                ),
              ),
              ...items.asMap().entries.map((entry) {
                int index = entry.key;
                var item = entry.value;
                return pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(color: pw.PdfColors.grey300, width: 0.5)),
                  ),
                  child: pw.Row(
                    children: [
                      pw.Expanded(flex: 1, child: pw.Text('${index + 1}', style: const pw.TextStyle(fontSize: 8))),
                      pw.Expanded(flex: 4, child: pw.Text(item.nameController.text.isNotEmpty ? item.nameController.text : 'Item', style: const pw.TextStyle(fontSize: 8))),
                      if (_isTaxEnabled) pw.Expanded(flex: 2, child: pw.Text(item.hsnController.text, style: const pw.TextStyle(fontSize: 8))),
                      pw.Expanded(flex: 1, child: pw.Text('${item.qty}', style: const pw.TextStyle(fontSize: 8))),
                      pw.Expanded(flex: 2, child: pw.Text(item.unitRate.toStringAsFixed(2), style: const pw.TextStyle(fontSize: 8))),
                      if (_isTaxEnabled) pw.Expanded(flex: 2, child: pw.Text('${item.taxPercent}%', style: const pw.TextStyle(fontSize: 8))),
                      pw.Expanded(flex: 2, child: pw.Text(item.grandTotal.toStringAsFixed(2), style: const pw.TextStyle(fontSize: 8))),
                    ],
                  ),
                );
              }),
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Payment Mode : Cash / Online', style: const pw.TextStyle(fontSize: 8)),
                      pw.SizedBox(height: 3),
                      pw.Text('Notes : Thank you for your business!', style: const pw.TextStyle(fontSize: 8, fontStyle: pw.FontStyle.italic)),
                    ],
                  ),
                  pw.Container(
                    width: 170,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [pw.Text('Sub Total', style: const pw.TextStyle(fontSize: 8)), pw.Text('Rs.${subtotal.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 8))]),
                        if (_isTaxEnabled) ...[
                          pw.SizedBox(height: 2),
                          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [pw.Text('Total Tax (GST)', style: const pw.TextStyle(fontSize: 8)), pw.Text('Rs.${totalTax.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 8))]),
                        ],
                        pw.Divider(thickness: 1),
                        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
                          pw.Text('Grand Total', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: pw.PdfColors.deepPurple)),
                          pw.Text('Rs.${grandTotal.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: pw.PdfColors.deepPurple)),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Thank You!', style: pw.TextStyle(fontSize: 12, fontStyle: pw.FontStyle.italic, color: pw.PdfColors.deepPurple)),
                ],
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  Future<void> _saveAndShareWhatsApp() async {
    if (_clientPhoneController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Client WhatsApp number is compulsory!')),
      );
      return;
    }

    setState(() => _isLoading = true);

    final now = DateTime.now();
    final formattedDate = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";

    final invoiceData = {
      "invoice_id": DateTime.now().millisecondsSinceEpoch,
      "user_id": UserSession.currentUser?['user_id'],
      "invoice_no": _invoiceNoController.text,
      "invoice_date": formattedDate,
      "billed_by_name": _billedByNameController.text,
      "billed_by_email": _billedByEmailController.text,
      "billed_by_address": _billedByAddressController.text,
      "billed_by_phone": _billedByPhoneController.text,
      "billed_to_name": _clientNameController.text,
      "billed_to_phone": _clientPhoneController.text,
      "billed_to_address": _clientAddressController.text,
      "subtotal": subtotal,
      "total_tax": totalTax,
      "grand_total": grandTotal,
      "is_tax_enabled": _isTaxEnabled,
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final String? invoicesStr = prefs.getString('invoices');
      List<dynamic> invoices = invoicesStr != null ? jsonDecode(invoicesStr) : [];
      invoices.add(invoiceData);
      await prefs.setString('invoices', jsonEncode(invoices));

      final pdfBytes = await _generatePdfBytes();
      final fileName = "${_invoiceNoController.text}.pdf";

      if (kIsWeb) {
        await Share.shareXFiles(
          [
            XFile.fromData(
              pdfBytes,
              name: fileName,
              mimeType: 'application/pdf',
            ),
          ],
          subject: "Invoice #${_invoiceNoController.text}",
        );
        String phone = _clientPhoneController.text.replaceAll(RegExp(r'[^0-9]'), '');
        final webWhatsAppUri = Uri.parse("https://wa.me/$phone");
        await launchUrl(webWhatsAppUri, mode: LaunchMode.externalApplication);
      } else {
        final output = await getTemporaryDirectory();
        final file = File("${output.path}/$fileName");
        await file.writeAsBytes(pdfBytes);

        if (!mounted) return;

        await Share.shareXFiles(
          [XFile(file.path)],
          subject: "Invoice #${_invoiceNoController.text}",
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invoice saved locally and PDF file ready!')),
      );

      _fetchNextInvoiceNumber();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error saving/sharing invoice: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'InVoice Generator',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.deepPurple),
              ),
              const SizedBox(height: 16),
              Card(
                color: Colors.deepPurple.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Bill Calculation Mode:', style: TextStyle(fontWeight: FontWeight.bold)),
                      Switch(
                        value: _isTaxEnabled,
                        activeThumbColor: Colors.deepPurple,
                        onChanged: (val) => setState(() => _isTaxEnabled = val),
                      ),
                      Text(_isTaxEnabled ? 'With Tax (GST)' : 'Without Tax', style: TextStyle(fontWeight: FontWeight.bold, color: _isTaxEnabled ? Colors.deepPurple : Colors.grey.shade700)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (UserSession.isLoggedIn) ...[
                TextField(
                  controller: _invoiceNoController,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'Invoice Number (Auto-Generated)',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.black12,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (!UserSession.isLoggedIn) ...[
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Billed By (Your Details)', style: TextStyle(fontWeight: FontWeight.bold)),
                            TextButton(onPressed: _showAuthDialog, child: const Text('Automate / Register')),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(controller: _billedByNameController, decoration: const InputDecoration(labelText: 'Business Name', border: OutlineInputBorder())),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            ElevatedButton.icon(
                              onPressed: _pickLogoImage,
                              icon: const Icon(Icons.image),
                              label: Text(UserSession.logoBytes == null ? 'Upload Logo' : 'Change Logo'),
                            ),
                            const SizedBox(width: 12),
                            if (UserSession.logoBytes != null) ...[
                              Image.memory(UserSession.logoBytes!, width: 40, height: 40, fit: BoxFit.cover),
                              const SizedBox(width: 8),
                              const Text('Logo loaded', style: TextStyle(fontSize: 12, color: Colors.green)),
                            ] else ...[
                              const Text('No logo selected', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(controller: _billedByEmailController, decoration: const InputDecoration(labelText: 'Business Email', border: OutlineInputBorder())),
                        const SizedBox(height: 8),
                        TextField(controller: _billedByAddressController, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder())),
                        const SizedBox(height: 8),
                        TextField(controller: _billedByPhoneController, decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder())),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Billed To (Client Details)', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      TextField(controller: _clientNameController, decoration: const InputDecoration(labelText: 'Client Name', border: OutlineInputBorder())),
                      const SizedBox(height: 8),
                      TextField(controller: _clientPhoneController, decoration: const InputDecoration(labelText: 'Client WhatsApp Number *', border: OutlineInputBorder())),
                      const SizedBox(height: 8),
                      TextField(controller: _clientAddressController, decoration: const InputDecoration(labelText: 'Client Address', border: OutlineInputBorder())),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Line Items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: Padding(
                      padding: const EdgeInsets.all(10.0),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(flex: 3, child: TextField(controller: item.nameController, decoration: const InputDecoration(labelText: 'Item Name'))),
                              if (_isTaxEnabled) ...[
                                const SizedBox(width: 8),
                                Expanded(flex: 2, child: TextField(controller: item.hsnController, decoration: const InputDecoration(labelText: 'HSN'))),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(child: TextField(controller: item.qtyController, decoration: const InputDecoration(labelText: 'Qty'))),
                              const SizedBox(width: 8),
                              Expanded(child: TextField(controller: item.rateController, decoration: const InputDecoration(labelText: 'Rate (Rs)'))),
                              if (_isTaxEnabled) ...[
                                const SizedBox(width: 8),
                                Expanded(child: TextField(controller: item.taxRateController, decoration: const InputDecoration(labelText: 'Tax %'))),
                              ],
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => setState(() => items.removeAt(index)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: () => setState(() => items.add(InvoiceItemModel())),
                icon: const Icon(Icons.add),
                label: const Text('Add Line Item'),
              ),
              const SizedBox(height: 16),
              Card(
                color: Colors.deepPurple.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Subtotal: Rs.${subtotal.toStringAsFixed(2)}'),
                      if (_isTaxEnabled) Text('GST Tax: Rs.${totalTax.toStringAsFixed(2)}'),
                      const Divider(),
                      Text('Grand Total: Rs.${grandTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: _isLoading ? null : _saveAndShareWhatsApp,
                child: Text(_isLoading ? 'Processing PDF...' : 'Save Locally & Share WhatsApp'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class InvoiceHistoryScreen extends StatefulWidget {
  const InvoiceHistoryScreen({super.key});

  @override
  State<InvoiceHistoryScreen> createState() => _InvoiceHistoryScreenState();
}

class _InvoiceHistoryScreenState extends State<InvoiceHistoryScreen> {
  List<dynamic> _invoices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchInvoices();
  }

  Future<void> _fetchInvoices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? invoicesStr = prefs.getString('invoices');
      List<dynamic> allInvoices = invoicesStr != null ? jsonDecode(invoicesStr) : [];

      final userId = UserSession.currentUser?['user_id'];
      if (!mounted) return;
      setState(() {
        _invoices = allInvoices.where((inv) => inv['user_id'] == userId).toList().reversed.toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _deleteInvoice(dynamic invoiceId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: const Text('Are you sure you want to delete this invoice?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final String? invoicesStr = prefs.getString('invoices');
        List<dynamic> allInvoices = invoicesStr != null ? jsonDecode(invoicesStr) : [];
        allInvoices.removeWhere((inv) => inv['invoice_id'] == invoiceId);
        await prefs.setString('invoices', jsonEncode(allInvoices));

        if (!mounted) return;
        setState(() {
          _invoices.removeWhere((inv) => inv['invoice_id'] == invoiceId);
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invoice deleted successfully')));
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error deleting: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text(
                'InVoice History',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.deepPurple),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _invoices.isEmpty
                      ? const Center(child: Text('No generated invoices found locally.'))
                      : ListView.builder(
                          itemCount: _invoices.length,
                          itemBuilder: (context, index) {
                            final inv = _invoices[index];
                            final dateStr = inv['invoice_date'] ?? 'N/A';
                            return Card(
                              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              child: ListTile(
                                leading: const Icon(Icons.description, color: Colors.deepPurple),
                                title: Text('Invoice #${inv['invoice_no'] ?? 'N/A'}'),
                                subtitle: Text('Billed To: ${inv['billed_to_name'] ?? 'Customer'}\nDate & Time: $dateStr'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('Rs.${inv['grand_total']?.toString() ?? '0.00'}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(Icons.delete, color: Colors.red),
                                      onPressed: () => _deleteInvoice(inv['invoice_id']),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileScreen extends StatefulWidget {
  final VoidCallback onLogout;
  const ProfileScreen({super.key, required this.onLogout});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditing = false;

  late TextEditingController _nameController;
  late TextEditingController _emailController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    _initControllers();
  }

  void _initControllers() {
    final user = UserSession.currentUser;
    _nameController = TextEditingController(text: user?['business_name'] ?? '');
    _emailController = TextEditingController(text: user?['email'] ?? '');
    _phoneController = TextEditingController(text: user?['phone_number'] ?? '');
    _addressController = TextEditingController(text: user?['address'] ?? '');
  }

  Future<void> _pickNewLogo() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );

    if (result != null && result.files.single.bytes != null) {
      setState(() {
        UserSession.logoBytes = result.files.single.bytes;
        if (UserSession.currentUser != null) {
          UserSession.currentUser!['business_logo'] = base64Encode(UserSession.logoBytes!);
        }
      });
    }
  }

  Future<void> _saveProfile() async {
    final userId = UserSession.currentUser?['user_id'];
    final logoBase64 = UserSession.logoBytes != null ? base64Encode(UserSession.logoBytes!) : (UserSession.currentUser?['business_logo'] ?? '');

    try {
      final prefs = await SharedPreferences.getInstance();
      final String? usersStr = prefs.getString('users');
      List<dynamic> users = usersStr != null ? jsonDecode(usersStr) : [];

      for (var u in users) {
        if (u['user_id'] == userId) {
          u['business_name'] = _nameController.text;
          u['business_logo'] = logoBase64;
          u['address'] = _addressController.text;
          u['phone_number'] = _phoneController.text;
          UserSession.currentUser = u;
          break;
        }
      }

      await prefs.setString('users', jsonEncode(users));
      UserSession.loadLogoFromUser();

      if (!mounted) return;
      setState(() {
        _isEditing = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated successfully')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error updating profile: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!UserSession.isLoggedIn) {
      return const Scaffold(
        body: Center(child: Text('Please login or register to view profile.')),
      );
    }

    final name = UserSession.currentUser?['business_name'];
    final phone = UserSession.currentUser?['phone_number'];
    final email = UserSession.currentUser?['email'];
    final address = UserSession.currentUser?['address'];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Profile Settings',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.deepPurple),
                ),
                IconButton(
                  icon: Icon(_isEditing ? Icons.close : Icons.edit, color: Colors.deepPurple),
                  onPressed: () => setState(() => _isEditing = !_isEditing),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      UserSession.logoBytes != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(40),
                              child: Image.memory(UserSession.logoBytes!, width: 80, height: 80, fit: BoxFit.cover),
                            )
                          : CircleAvatar(
                              radius: 40,
                              backgroundColor: Colors.deepPurple,
                              child: Text(
                                name != null && name.isNotEmpty ? name[0].toUpperCase() : 'B',
                                style: const TextStyle(fontSize: 32, color: Colors.white),
                              ),
                            ),
                      if (_isEditing)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: CircleAvatar(
                            radius: 14,
                            backgroundColor: Colors.deepPurple,
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                              onPressed: _pickNewLogo,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name ?? 'No Business Name Provided',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (_isEditing) ...[
              TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Business Name', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _emailController, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _phoneController, decoration: const InputDecoration(labelText: 'Phone Number', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _addressController, decoration: const InputDecoration(labelText: 'Address', border: OutlineInputBorder())),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.deepPurple, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
                onPressed: _saveProfile,
                child: const Text('Save Changes'),
              ),
            ] else ...[
              ListTile(
                leading: const Icon(Icons.email),
                title: const Text('Email'),
                subtitle: Text(email ?? 'Not provided'),
              ),
              ListTile(
                leading: const Icon(Icons.phone),
                title: const Text('Phone Number'),
                subtitle: Text(phone ?? 'Not provided'),
              ),
              ListTile(
                leading: const Icon(Icons.home),
                title: const Text('Address'),
                subtitle: Text(address ?? 'Not provided'),
              ),
            ],
            const SizedBox(height: 30),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
              onPressed: () {
                UserSession.currentUser = null;
                UserSession.logoBytes = null;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logged out successfully')));
                widget.onLogout();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
            ),
          ],
        ),
      ),
    );
  }
}

class AuthDialog extends StatefulWidget {
  final VoidCallback onSuccess;
  const AuthDialog({super.key, required this.onSuccess});

  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final _bNameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _isLogin = true;
  int _step = 1;
  int? _registeredUserId;

  Future<void> _pickSetupLogo() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );

    if (result != null && result.files.single.bytes != null) {
      setState(() {
        UserSession.logoBytes = result.files.single.bytes;
      });
    }
  }

  Future<void> _submitStep1() async {
    final prefs = await SharedPreferences.getInstance();
    final String? usersStr = prefs.getString('users');
    List<dynamic> users = usersStr != null ? jsonDecode(usersStr) : [];

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (_isLogin) {
      var foundUser = users.firstWhere(
        (u) => u['email'] == email && u['password'] == password,
        orElse: () => null,
      );

      if (foundUser != null) {
        UserSession.currentUser = foundUser;
        UserSession.loadLogoFromUser();
        widget.onSuccess();
        if (!mounted) return;
        Navigator.pop(context);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid email or password')));
      }
    } else {
      bool exists = users.any((u) => u['email'] == email);
      if (exists) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Email already registered')));
        return;
      }

      int newUserId = DateTime.now().millisecondsSinceEpoch;
      Map<String, dynamic> newUser = {
        'user_id': newUserId,
        'email': email,
        'password': password,
        'business_name': '',
        'business_logo': '',
        'address': '',
        'phone_number': '',
      };

      users.add(newUser);
      await prefs.setString('users', jsonEncode(users));

      if (!mounted) return;
      setState(() {
        _registeredUserId = newUserId;
        _step = 2;
      });
    }
  }

  Future<void> _submitStep2() async {
    final prefs = await SharedPreferences.getInstance();
    final String? usersStr = prefs.getString('users');
    List<dynamic> users = usersStr != null ? jsonDecode(usersStr) : [];

    final logoBase64 = UserSession.logoBytes != null ? base64Encode(UserSession.logoBytes!) : '';

    for (var u in users) {
      if (u['user_id'] == _registeredUserId) {
        u['business_name'] = _bNameController.text;
        u['business_logo'] = logoBase64;
        u['address'] = _addressController.text;
        u['phone_number'] = _phoneController.text;
        UserSession.currentUser = u;
        break;
      }
    }

    await prefs.setString('users', jsonEncode(users));
    UserSession.loadLogoFromUser();

    if (!mounted) return;
    widget.onSuccess();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_step == 1 ? (_isLogin ? 'Login' : 'Register Account') : 'Setup Business Profile'),
      content: SingleChildScrollView(
        child: _step == 1
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: _emailController, decoration: const InputDecoration(labelText: 'Email')),
                  TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                  TextButton(
                    onPressed: _step == 1 ? () => setState(() => _isLogin = !_isLogin) : null,
                    child: Text(_isLogin ? 'Need an account? Register' : 'Already registered? Login'),
                  )
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: _bNameController, decoration: const InputDecoration(labelText: 'Business Name')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      ElevatedButton.icon(
                        onPressed: _pickSetupLogo,
                        icon: const Icon(Icons.image),
                        label: Text(UserSession.logoBytes == null ? 'Upload Logo' : 'Change Logo'),
                      ),
                      const SizedBox(width: 8),
                      if (UserSession.logoBytes != null)
                        const Text('Logo selected', style: TextStyle(color: Colors.green, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(controller: _addressController, decoration: const InputDecoration(labelText: 'Address')),
                  const SizedBox(height: 12),
                  TextField(controller: _phoneController, decoration: const InputDecoration(labelText: 'Phone Number')),
                ],
              ),
      ),
      actions: [
        ElevatedButton(
          onPressed: _step == 1 ? _submitStep1 : _submitStep2,
          child: Text(_step == 1 ? (_isLogin ? 'Login' : 'Next') : 'Complete Registration'),
        )
      ],
    );
  }
}