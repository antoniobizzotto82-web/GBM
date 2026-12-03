import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const GBMApp());

const navy = Color(0xFF071A43);
const blue = Color(0xFF0759D8);
const purple = Color(0xFF8A2BE2);
const gold = Color(0xFFD5AD4B);

class GBMApp extends StatelessWidget {
  const GBMApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'GBM',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: blue),
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF4F6FA),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        isDense: true,
      ),
    ),
    home: const HomePage(),
  );
}

class ServiceInfo {
  final String id;
  final String name;
  final String asset;
  final Color accent;
  const ServiceInfo(this.id, this.name, this.asset, this.accent);
}
const services = [
  ServiceInfo('servicios', 'GBM Servicios', 'assets/gbm_servicios.jpg', gold),
  ServiceInfo('ledflex', 'GBM LED Flex', 'assets/gbm_led_flex.jpg', purple),
];

class DocLine {
  String description;
  double quantity;
  double unitPrice;
  DocLine({this.description = '', this.quantity = 1, this.unitPrice = 0});
  double get amount => quantity * unitPrice;
  Map<String, dynamic> toJson() => {'description': description, 'quantity': quantity, 'unitPrice': unitPrice};
  factory DocLine.fromJson(Map<String, dynamic> j) => DocLine(
    description: j['description'] ?? '',
    quantity: (j['quantity'] as num? ?? 1).toDouble(),
    unitPrice: (j['unitPrice'] as num? ?? 0).toDouble(),
  );
}

class GbmDoc {
  String id, serviceId, type, number, customer, phone, address;
  DateTime date;
  List<DocLine> lines;
  GbmDoc({required this.id, required this.serviceId, required this.type, required this.number,
    required this.customer, required this.phone, required this.address, required this.date, required this.lines});
  double get total => lines.fold(0, (s, l) => s + l.amount);
  Map<String, dynamic> toJson() => {
    'id': id, 'serviceId': serviceId, 'type': type, 'number': number,
    'customer': customer, 'phone': phone, 'address': address,
    'date': date.toIso8601String(), 'lines': lines.map((e) => e.toJson()).toList(),
  };
  factory GbmDoc.fromJson(Map<String, dynamic> j) => GbmDoc(
    id: j['id'], serviceId: j['serviceId'], type: j['type'], number: j['number'],
    customer: j['customer'] ?? '', phone: j['phone'] ?? '', address: j['address'] ?? '',
    date: DateTime.tryParse(j['date'] ?? '') ?? DateTime.now(),
    lines: ((j['lines'] as List?) ?? []).map((e) => DocLine.fromJson(Map<String, dynamic>.from(e))).toList(),
  );
}

String money(double v) => NumberFormat.currency(locale: 'es_AR', symbol: '\$', decimalDigits: 2).format(v);
String dateStr(DateTime d) => DateFormat('dd/MM/yyyy').format(d);

class Store {
  static const docsKey = 'gbm_docs_v1';
  static const countersKey = 'gbm_counters_v1';
  static Future<List<GbmDoc>> all() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(docsKey);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).map((e) => GbmDoc.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) { return []; }
  }
  static Future<void> saveDoc(GbmDoc doc) async {
    final p = await SharedPreferences.getInstance();
    final docs = await all();
    final idx = docs.indexWhere((d) => d.id == doc.id);
    if (idx >= 0) { docs[idx] = doc; } else { docs.add(doc); }
    await p.setString(docsKey, jsonEncode(docs.map((d) => d.toJson()).toList()));
  }
  static Future<String> nextNumber(String serviceId, String type) async {
    final p = await SharedPreferences.getInstance();
    final counters = Map<String, int>.from((jsonDecode(p.getString(countersKey) ?? '{}') as Map).map((k,v) => MapEntry(k, v as int)));
    final key = '$serviceId-$type';
    final n = (counters[key] ?? 0) + 1;
    counters[key] = n;
    await p.setString(countersKey, jsonEncode(counters));
    return '${type == 'Presupuesto' ? 'P' : 'X'}-${n.toString().padLeft(2, '0')}';
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('GBM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2)), centerTitle: true,
      backgroundColor: navy, foregroundColor: Colors.white,
      leading: Builder(builder: (ctx) => IconButton(icon: const Icon(Icons.menu), onPressed: () => Scaffold.of(ctx).openDrawer())),
      actions: [IconButton(icon: const Icon(Icons.history), tooltip: 'Historial', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryPage())))],
    ),
    drawer: Drawer(child: SafeArea(child: ListView(children: [
      const DrawerHeader(decoration: BoxDecoration(color: navy), child: Center(child: Text('GBM', style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)))),
      ListTile(leading: const Icon(Icons.history), title: const Text('Historial de documentos'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const HistoryPage())); }),
      ListTile(leading: const Icon(Icons.download), title: const Text('Exportar historial completo'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const ExportPage())); }),
    ]))),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
      const SizedBox(height: 12),
      const Text('Seleccioná tu servicio', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 18),
      for (final s in services) Padding(padding: const EdgeInsets.only(bottom: 16), child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ServicePage(service: s))),
        child: Container(height: 205, decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(18), border: Border.all(color: s.accent, width: 2), boxShadow: [BoxShadow(color: s.accent.withOpacity(.2), blurRadius: 14)]),
          clipBehavior: Clip.antiAlias, child: Stack(fit: StackFit.expand, children: [
            Image.asset(s.asset, fit: BoxFit.cover),
            Align(alignment: Alignment.bottomCenter, child: Container(height: 46, color: Colors.black.withOpacity(.72), alignment: Alignment.center, child: Text(s.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)))),
          ])),
      )),
      const SizedBox(height: 6),
      const Text('Presupuestos y comprobantes internos con numeración separada.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
    ])),
  );
}

class ServicePage extends StatelessWidget {
  final ServiceInfo service;
  const ServicePage({super.key, required this.service});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(service.name), backgroundColor: navy, foregroundColor: Colors.white,
      actions: [IconButton(icon: const Icon(Icons.cloud_download), tooltip: 'Exportar documentos', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ExportPage(initialService: service.id))))]),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset(service.asset, height: 180, fit: BoxFit.cover)),
      const SizedBox(height: 20),
      _MenuButton(icon: Icons.description, title: 'Presupuesto', color: blue, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DocumentEditorPage(service: service, type: 'Presupuesto')))),
      const SizedBox(height: 14),
      _MenuButton(icon: Icons.receipt_long, title: 'Facturación — Talonario X', color: purple, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DocumentEditorPage(service: service, type: 'Talonario X')))),
      const SizedBox(height: 14),
      _MenuButton(icon: Icons.history, title: 'Ver historial', color: navy, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HistoryPage(serviceId: service.id)))),
      _MenuButton(icon: Icons.cloud_download, title: 'Exportar documentos', color: Colors.teal, onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ExportPage(initialService: service.id)))),
    ]),
  );
}

class _MenuButton extends StatelessWidget {
  final IconData icon; final String title; final Color color; final VoidCallback onTap;
  const _MenuButton({required this.icon, required this.title, required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => SizedBox(height: 66, child: FilledButton.icon(
    style: FilledButton.styleFrom(backgroundColor: color, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    onPressed: onTap, icon: Icon(icon, size: 26), label: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))));
}

class DocumentEditorPage extends StatefulWidget {
  final ServiceInfo service; final String type;
  const DocumentEditorPage({super.key, required this.service, required this.type});
  @override State<DocumentEditorPage> createState() => _DocumentEditorPageState();
}
class _DocumentEditorPageState extends State<DocumentEditorPage> {
  final customer = TextEditingController(), phone = TextEditingController(), address = TextEditingController();
  final List<_LineControllers> lines = [_LineControllers()];
  bool saving = false;
  double get total => lines.fold(0, (sum, l) => sum + ((double.tryParse(l.qty.text.replaceAll(',', '.')) ?? 0) * (double.tryParse(l.price.text.replaceAll(',', '.')) ?? 0)));
  @override void dispose() { customer.dispose(); phone.dispose(); address.dispose(); for (final l in lines) { l.dispose(); } super.dispose(); }
  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final number = await Store.nextNumber(widget.service.id, widget.type == 'Presupuesto' ? 'Presupuesto' : 'Talonario X');
      final doc = GbmDoc(id: DateTime.now().microsecondsSinceEpoch.toString(), serviceId: widget.service.id, type: widget.type, number: number,
        customer: customer.text.trim(), phone: phone.text.trim(), address: address.text.trim(), date: DateTime.now(),
        lines: lines.map((l) => DocLine(description: l.desc.text.trim(), quantity: double.tryParse(l.qty.text.replaceAll(',', '.')) ?? 0, unitPrice: double.tryParse(l.price.text.replaceAll(',', '.')) ?? 0)).toList());
      await Store.saveDoc(doc);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Documento ${doc.number} guardado')));
      await showDocumentActions(context, doc, widget.service);
    } finally { if (mounted) setState(() => saving = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.type == 'Presupuesto' ? 'Presupuesto' : 'Facturación — Talonario X'), backgroundColor: navy, foregroundColor: Colors.white),
    body: ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset(widget.service.asset, height: 90, fit: BoxFit.cover))),
        if (widget.type == 'Talonario X') Container(margin: const EdgeInsets.only(left: 8), width: 64, height: 72, alignment: Alignment.center, decoration: BoxDecoration(border: Border.all(width: 3), borderRadius: BorderRadius.circular(5)), child: const Text('X', style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900))),
      ]),
      const SizedBox(height: 8),
      const Text('GBM  •  2665 13 1805  •  2664 26 9688', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Señores', style: Theme.of(context).textTheme.titleMedium), const SizedBox(height: 7),
        TextField(controller: customer, decoration: const InputDecoration(labelText: 'Nombre del comprador')),
        const SizedBox(height: 9),
        TextField(controller: address, decoration: const InputDecoration(labelText: 'Domicilio (opcional)')),
        const SizedBox(height: 9),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Número de teléfono')),
      ]))),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('Detalle del servicio', style: Theme.of(context).textTheme.titleLarge),
        IconButton(onPressed: () => setState(() => lines.add(_LineControllers())), icon: const Icon(Icons.add_circle, color: blue), tooltip: 'Agregar renglón'),
      ]),
      for (int i=0; i<lines.length; i++) Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
        Row(children: [Expanded(child: Text('Ítem ${i+1}', style: const TextStyle(fontWeight: FontWeight.bold))), if (lines.length > 1) IconButton(onPressed: () => setState(() { lines[i].dispose(); lines.removeAt(i); }), icon: const Icon(Icons.delete_outline))]),
        TextField(controller: lines[i].desc, decoration: const InputDecoration(labelText: 'Descripción del servicio')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: lines[i].qty, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Cantidad'), onChanged: (_) => setState(() {}))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: lines[i].price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Precio unitario'), onChanged: (_) => setState(() {}))),
        ]),
        const SizedBox(height: 6),
        Align(alignment: Alignment.centerRight, child: Text('Importe: ${money((double.tryParse(lines[i].qty.text.replaceAll(',', '.')) ?? 0) * (double.tryParse(lines[i].price.text.replaceAll(',', '.')) ?? 0))}', style: const TextStyle(fontWeight: FontWeight.bold))),
      ]))),
      Card(color: const Color(0xFFE8F0FF), child: Padding(padding: const EdgeInsets.all(16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        const Text('TOTAL', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)), Text(money(total), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: navy)),
      ]))),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: saving ? null : save, icon: const Icon(Icons.save), label: Text(saving ? 'Guardando...' : 'Guardar documento y generar PDF')),
    ]),
  );
}

class _LineControllers {
  final desc = TextEditingController(), qty = TextEditingController(text: '1'), price = TextEditingController(text: '0');
  void dispose() { desc.dispose(); qty.dispose(); price.dispose(); }
}

Future<Uint8List> makePdf(List<GbmDoc> docs) async {
  final pdf = pw.Document();
  for (final d in docs) {
    final service = services.firstWhere((s) => s.id == d.serviceId, orElse: () => services.first);
    final logo = await rootBundle.load(service.asset);
    final img = pw.MemoryImage(logo.buffer.asUint8List());
    pdf.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(28), build: (ctx) {
      return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Container(height: 74, child: pw.Image(img, fit: pw.BoxFit.contain)),
            pw.SizedBox(height: 6),
            pw.Text('2665 13 1805   •   2664 26 9688', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          ])),
          if (d.type == 'Talonario X') pw.Container(width: 64, height: 64, alignment: pw.Alignment.center, decoration: pw.BoxDecoration(border: pw.Border.all(width: 2)), child: pw.Text('X', style: pw.TextStyle(fontSize: 46, fontWeight: pw.FontWeight.bold))),
        ]),
        pw.SizedBox(height: 14),
        pw.Container(color: PdfColors.blue900, padding: const pw.EdgeInsets.all(9), child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(d.type == 'Presupuesto' ? 'PRESUPUESTO' : 'COMPROBANTE INTERNO', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
          pw.Text('N° ${d.number}   Fecha: ${dateStr(d.date)}', style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
        ])),
        pw.SizedBox(height: 12),
        pw.Text('Señores: ${d.customer}'),
        if (d.address.isNotEmpty) pw.Text('Domicilio: ${d.address}'),
        if (d.phone.isNotEmpty) pw.Text('Teléfono: ${d.phone}'),
        pw.SizedBox(height: 12),
        pw.Table(border: pw.TableBorder.all(color: PdfColors.grey600), columnWidths: {0: const pw.FixedColumnWidth(44), 1: const pw.FlexColumnWidth(4), 2: const pw.FlexColumnWidth(1.6), 3: const pw.FlexColumnWidth(1.8)}, children: [
          pw.TableRow(decoration: const pw.BoxDecoration(color: PdfColors.grey300), children: [
            for (final h in ['Cant.', 'Descripción', 'P. unitario', 'Importe']) pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(h, style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
          ]),
          for (final l in d.lines) pw.TableRow(children: [
            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(NumberFormat('0.##').format(l.quantity))),
            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(l.description)),
            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(money(l.unitPrice))),
            pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(money(l.amount))),
          ]),
        ]),
        pw.SizedBox(height: 12),
        pw.Align(alignment: pw.Alignment.centerRight, child: pw.Container(width: 230, padding: const pw.EdgeInsets.all(10), color: PdfColors.grey200, child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('TOTAL', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
          pw.Text(money(d.total), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
        ]))),
        pw.Spacer(),
        pw.Center(child: pw.Text(d.type == 'Talonario X' ? 'Comprobante interno — Sin validez fiscal' : 'Presupuesto sujeto a confirmación', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700))),
      ]);
    }));
  }
  return pdf.save();
}

Future<void> showDocumentActions(BuildContext context, GbmDoc doc, ServiceInfo service) async {
  final bytes = await makePdf([doc]);
  if (!context.mounted) return;
  await showModalBottomSheet(context: context, builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(18), child: Column(mainAxisSize: MainAxisSize.min, children: [
    Text('Documento ${doc.number} guardado', style: Theme.of(ctx).textTheme.titleLarge),
    const SizedBox(height: 12),
    ListTile(leading: const Icon(Icons.picture_as_pdf), title: const Text('Abrir / imprimir PDF'), onTap: () async { Navigator.pop(ctx); await Printing.layoutPdf(onLayout: (_) async => bytes); }),
    ListTile(leading: const Icon(Icons.share), title: const Text('Compartir PDF por WhatsApp u otra app'), onTap: () async {
      Navigator.pop(ctx);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/GBM_${service.id}_${doc.number.replaceAll('-', '_')}.pdf');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: 'Documento GBM ${doc.number}');
    }),
    ListTile(leading: const Icon(Icons.done), title: const Text('Listo'), onTap: () => Navigator.pop(ctx)),
  ]))));
}

class HistoryPage extends StatefulWidget {
  final String? serviceId;
  const HistoryPage({super.key, this.serviceId});
  @override State<HistoryPage> createState() => _HistoryPageState();
}
class _HistoryPageState extends State<HistoryPage> {
  List<GbmDoc> docs = [];
  @override void initState() { super.initState(); load(); }
  Future<void> load() async { final all = await Store.all(); if (!mounted) return; setState(() { docs = all.where((d) => widget.serviceId == null || d.serviceId == widget.serviceId).toList().reversed.toList(); }); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Historial'), backgroundColor: navy, foregroundColor: Colors.white,
      actions: [IconButton(icon: const Icon(Icons.download), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ExportPage(initialService: widget.serviceId))))]),
    body: docs.isEmpty ? const Center(child: Text('Todavía no hay documentos guardados.')) : ListView.builder(itemCount: docs.length, itemBuilder: (ctx, i) {
      final d = docs[i]; final s = services.firstWhere((x) => x.id == d.serviceId, orElse: () => services.first);
      return Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6), child: ListTile(
        leading: Icon(d.type == 'Presupuesto' ? Icons.description : Icons.receipt_long, color: d.type == 'Presupuesto' ? blue : purple),
        title: Text('${d.number} • ${d.customer.isEmpty ? 'Sin nombre' : d.customer}'),
        subtitle: Text('${s.name} · ${d.type} · ${dateStr(d.date)}'),
        trailing: Text(money(d.total), style: const TextStyle(fontWeight: FontWeight.bold)),
        onTap: () => showDocumentActions(context, d, s),
      ));
    }),
  );
}

class ExportPage extends StatefulWidget {
  final String? initialService;
  const ExportPage({super.key, this.initialService});
  @override State<ExportPage> createState() => _ExportPageState();
}
class _ExportPageState extends State<ExportPage> {
  String serviceId = 'all', type = 'all';
  final from = TextEditingController(text: '1'), to = TextEditingController(text: '100');
  bool busy = false;
  @override void initState() { super.initState(); serviceId = widget.initialService ?? 'all'; }
  @override void dispose() { from.dispose(); to.dispose(); super.dispose(); }
  Future<void> export() async {
    setState(() => busy = true);
    try {
      final all = await Store.all();
      bool matches(GbmDoc d) {
        if (serviceId != 'all' && d.serviceId != serviceId) return false;
        if (type == 'pres' && d.type != 'Presupuesto') return false;
        if (type == 'x' && d.type != 'Talonario X') return false;
        final n = int.tryParse(d.number.split('-').last) ?? 0;
        final a = int.tryParse(from.text) ?? 1, b = int.tryParse(to.text) ?? 999999;
        return n >= a && n <= b;
      }
      final selected = all.where(matches).toList()..sort((a,b) => a.date.compareTo(b.date));
      if (selected.isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay documentos en ese rango.')));
        return;
      }
      final bytes = await makePdf(selected);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/GBM_historial_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(bytes);
      if (!mounted) return;
      await showModalBottomSheet(context: context, builder: (ctx) => SafeArea(child: Wrap(children: [
        ListTile(leading: const Icon(Icons.picture_as_pdf), title: Text('PDF generado: ${selected.length} documento(s)'), onTap: () async { Navigator.pop(ctx); await Printing.layoutPdf(onLayout: (_) async => bytes); }),
        ListTile(leading: const Icon(Icons.share), title: const Text('Compartir PDF por WhatsApp u otra app'), onTap: () async { Navigator.pop(ctx); await Share.shareXFiles([XFile(file.path)], text: 'Historial GBM: ${selected.length} documentos'); }),
      ])));
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exportar documentos'), backgroundColor: navy, foregroundColor: Colors.white),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      DropdownButtonFormField<String>(value: serviceId, decoration: const InputDecoration(labelText: 'Servicio'), items: const [
        DropdownMenuItem(value: 'all', child: Text('Todos los servicios')),
        DropdownMenuItem(value: 'servicios', child: Text('GBM Servicios')),
        DropdownMenuItem(value: 'ledflex', child: Text('GBM LED Flex')),
      ], onChanged: (v) => setState(() => serviceId = v ?? 'all')),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(value: type, decoration: const InputDecoration(labelText: 'Tipo de documento'), items: const [
        DropdownMenuItem(value: 'all', child: Text('Todos')),
        DropdownMenuItem(value: 'pres', child: Text('Presupuestos')),
        DropdownMenuItem(value: 'x', child: Text('Talonario X')),
      ], onChanged: (v) => setState(() => type = v ?? 'all')),
      const SizedBox(height: 12),
      const Text('Rango de numeración (por ejemplo, 1 al 100)'),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: TextField(controller: from, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Desde N°'))),
        const SizedBox(width: 12),
        Expanded(child: TextField(controller: to, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Hasta N°'))),
      ]),
      const SizedBox(height: 18),
      FilledButton.icon(onPressed: busy ? null : export, icon: const Icon(Icons.picture_as_pdf), label: Text(busy ? 'Generando...' : 'Generar PDF y compartir')),
      const SizedBox(height: 12),
      const Text('Los documentos se guardan localmente en este celular. Los comprobantes Talonario X son internos y no tienen validez fiscal.', style: TextStyle(color: Colors.black54)),
    ]),
  );
}
