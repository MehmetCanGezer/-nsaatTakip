<<<<<<< HEAD
import 'package:flutter/material.dart';
=======
>>>>>>> fcc10c9891c0739bba374397f57d33b07bede99e
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
<<<<<<< HEAD
import 'package:cloud_firestore/cloud_firestore.dart';
import 'main.dart'; // Proje modellerine erişim için
import 'package:provider/provider.dart';
import 'auth_service.dart';

class PdfService {
  // 1. Dinamik Seçim Menüsü
  static Future<void> showReportMenu(
    BuildContext context, {
    ProjectItem? currentProject,
  }) async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Rapor Türünü Seçin",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E3A8A),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.domain, color: Color(0xFF1E3A8A)),
                title: const Text("Genel Finansal Rapor"),
                subtitle: const Text("Tüm şantiyelerin toplam durumu"),
                onTap: () {
                  Navigator.pop(ctx);
                  _generateAndShowReport(context, isGeneral: true);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.business_center,
                  color: Color(0xFF1E3A8A),
                ),
                title: const Text("Projeye Özel Rapor"),
                subtitle: const Text("Sadece belirli bir şantiyenin durumu"),
                onTap: () {
                  Navigator.pop(ctx);
                  _showProjectSelection(context);
                },
              ),
              if (currentProject != null)
                ListTile(
                  leading: const Icon(
                    Icons.insert_chart_outlined,
                    color: Color(0xFF1E3A8A),
                  ),
                  title: Text("${currentProject.title} Raporu"),
                  subtitle: const Text("Şu anki projenin raporu"),
                  onTap: () {
                    Navigator.pop(ctx);
                    _generateAndShowReport(
                      context,
                      isGeneral: false,
                      projectId: currentProject.id,
                      projectName: currentProject.title,
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  static Future<void> _showProjectSelection(BuildContext context) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final uid = auth.userModel?.uid ?? '';

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            "Proje Seçin",
            style: TextStyle(color: Color(0xFF1E3A8A)),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 300,
            child: FutureBuilder<QuerySnapshot>(
              future: FirebaseFirestore.instance
                  .collection('projects')
                  .where('isDeleted', isEqualTo: false)
                  .where('uID', isEqualTo: uid)
                  .get(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF1E3A8A)),
                  );
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("Aktif proje bulunamadı."));
                }
                final projects = snapshot.data!.docs;
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: projects.length,
                  itemBuilder: (context, index) {
                    final data = projects[index].data() as Map<String, dynamic>;
                    final pName = data['title'] ?? data['n'] ?? 'İsimsiz Proje';
                    final pId = projects[index].id;
                    return ListTile(
                      leading: const Icon(
                        Icons.folder,
                        color: Color(0xFF1E3A8A),
                      ),
                      title: Text(pName),
                      onTap: () {
                        Navigator.pop(ctx);
                        _generateAndShowReport(
                          context,
                          isGeneral: false,
                          projectId: pId,
                          projectName: pName,
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }

  static Future<void> _generateAndShowReport(
    BuildContext context, {
    required bool isGeneral,
    String? projectId,
    String? projectName,
  }) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final uid = auth.userModel?.uid ?? '';

    // Loading State
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF1E3A8A)),
                SizedBox(height: 16),
                Text(
                  "Rapor Hazırlanıyor...",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      List<TransactionItem> transactions = [];

      // Firebase Veri Çekimi (Data Fetching)
      // Yalnızca uID (Asc) ve t (Asc) dizinini kullanmak için sorguyu sadeleştiriyoruz.
      Query query = FirebaseFirestore.instance
          .collection('transactions')
          .where('uID', isEqualTo: uid)
          .orderBy('t');

      final snapshot = await query.get();

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;

        // Dizin hatasını önlemek için pID ve isDeleted filtrelerini Dart tarafında yakalıyoruz
        if (data['isDeleted'] == true) continue;
        if (!isGeneral && projectId != null && data['pID'] != projectId)
          continue;

        final type = data['type'] as String? ?? 'expense';
        transactions.add(
          TransactionItem(
            id: doc.id,
            title:
                data['title'] as String? ?? data['desc'] as String? ?? 'İşlem',
            amount:
                (data['amount'] as num?)?.toDouble() ??
                (data['a'] as num?)?.toDouble() ??
                0.0,
            isIncome: type == 'income',
            date: (data['t'] as Timestamp?)?.toDate() ?? DateTime.now(),
          ),
        );
      }

      // PDF Tasarımını Oluştur (UI/PDF)
      final reportTitle = isGeneral
          ? "Genel Finansal Rapor"
          : "$projectName Finansal Raporu";
      final pdf = await _buildPdfDocument(transactions, reportTitle);

      if (context.mounted) Navigator.pop(context); // Close loading

      // Önizleme ve Çıktı (Printing.layoutPdf)
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
        name: isGeneral ? 'Genel_Rapor.pdf' : '${projectName}_Rapor.pdf',
      );
    } on FirebaseException catch (e) {
      if (context.mounted) Navigator.pop(context); // Loading'i kapat

      if (e.code == 'failed-precondition' ||
          (e.message?.contains('index') ?? false)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Dizin oluşturuluyor, lütfen birkaç dakika sonra tekrar deneyin.',
              ),
            ),
          );
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Veritabanı Hatası: ${e.message}")),
          );
        }
      }
    } catch (e) {
      if (context.mounted) Navigator.pop(context);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Hata oluştu: $e")));
      }
    }
  }

  static Future<pw.Document> _buildPdfDocument(
    List<TransactionItem> transactions,
    String reportTitle,
  ) async {
    final pdf = pw.Document();

    // Türkçe destekli Google Fontları
    final fontRegular = await PdfGoogleFonts.robotoRegular();
    final fontBold = await PdfGoogleFonts.robotoBold();

    final formatCurrency = NumberFormat.currency(
      locale: "tr_TR",
      symbol: "₺",
      decimalDigits: 2,
    );
    final dateFormatter = DateFormat('dd.MM.yyyy', 'tr_TR');

    // NetMaliyet Kurumsal Teması
    final primaryColor = PdfColor.fromInt(0xFF1E3A8A); // Lacivert
    final textColor = PdfColors.black;
    final greyColor = PdfColors.grey700;

    double totalIncome = 0;
    double totalExpense = 0;

    List<Map<String, dynamic>> rows = [];
    double currentBalance = 0;

    // Kümülatif Hesaplamalar
    for (var tx in transactions) {
      if (tx.isIncome) {
        totalIncome += tx.amount;
        currentBalance += tx.amount;
      } else {
        totalExpense += tx.amount;
        currentBalance -= tx.amount;
      }

      rows.add({
        'date': dateFormatter.format(tx.date),
        'title': tx.title,
        'income': tx.isIncome ? formatCurrency.format(tx.amount) : "-",
        'expense': !tx.isIncome ? formatCurrency.format(tx.amount) : "-",
        'balance': formatCurrency.format(currentBalance),
      });
    }

    final netProfit = totalIncome - totalExpense;

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          theme: pw.ThemeData.withFont(base: fontRegular, bold: fontBold),
        ),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  "NetMaliyet Finansal Raporu",
                  style: pw.TextStyle(
                    color: primaryColor,
                    fontSize: 24,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  dateFormatter.format(DateTime.now()),
                  style: pw.TextStyle(color: greyColor, fontSize: 12),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              reportTitle,
              style: pw.TextStyle(color: greyColor, fontSize: 14),
            ),
            pw.Divider(color: primaryColor, thickness: 2),
            pw.SizedBox(height: 20),
          ],
        ),
        build: (context) => [
          // Veri Tablosu
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey300),
            columnWidths: {
              0: const pw.FlexColumnWidth(2), // Tarih
              1: const pw.FlexColumnWidth(4), // Açıklama
              2: const pw.FlexColumnWidth(2), // Gelir
              3: const pw.FlexColumnWidth(2), // Gider
              4: const pw.FlexColumnWidth(2), // Bakiye
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: primaryColor),
                children:
                    ['İşlem Tarihi', 'Açıklama', 'Gelir', 'Gider', 'Bakiye']
                        .map(
                          (t) => pw.Padding(
                            padding: const pw.EdgeInsets.all(8),
                            child: pw.Text(
                              t,
                              style: pw.TextStyle(
                                color: PdfColors.white,
                                fontWeight: pw.FontWeight.bold,
                                fontSize: 11,
                              ),
                              textAlign: pw.TextAlign.center,
                            ),
                          ),
                        )
                        .toList(),
              ),
              ...rows.map(
                (row) => pw.TableRow(
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        row['date'],
                        style: pw.TextStyle(color: textColor, fontSize: 10),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        row['title'],
                        style: pw.TextStyle(color: textColor, fontSize: 10),
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        row['income'],
                        style: pw.TextStyle(
                          color: PdfColors.green700,
                          fontSize: 10,
                        ),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        row['expense'],
                        style: pw.TextStyle(
                          color: PdfColors.red700,
                          fontSize: 10,
                        ),
                        textAlign: pw.TextAlign.right,
                      ),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text(
                        row['balance'],
                        style: pw.TextStyle(
                          color: textColor,
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                        ),
                        textAlign: pw.TextAlign.right,
                      ),
=======
import 'models.dart';

class PdfService {
  static Future<void> generateAndPrintInvoice({
    required String projectName,
    GelirKalem? gelir,
    GiderKalem? gider,
    double? hakedis,
    double? kalan,
  }) async {
    final pdf = pw.Document();
    final isGelir = gelir != null;
    final dynamic item = isGelir ? gelir : gider!;
    final colors = PdfColors.blue;

    // Türkçe karakter desteği için font yükle
    final font = await PdfGoogleFonts.robotoRegular();
    final boldFont = await PdfGoogleFonts.robotoBold();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(
          base: font,
          bold: boldFont,
        ),
        build: (pw.Context context) {
          final showContractInfo = ((isGelir && gelir.sozlesmeTutari != null) ||
                  (!isGelir && gider?.sozlesmeTutari != null)) &&
              hakedis != null &&
              kalan != null;

          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'DALLAS İNŞAAT',
                    style: pw.TextStyle(
                        fontSize: 24,
                        fontWeight: pw.FontWeight.bold,
                        color: colors),
                  ),
                  pw.Text(
                    isGelir ? 'TAHSİLAT MAKBUZU' : 'GİDER BELGESİ',
                    style: pw.TextStyle(
                        fontSize: 18, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              pw.Divider(thickness: 2, color: colors),
              pw.SizedBox(height: 20),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Proje: $projectName',
                          style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                      pw.Text(
                          'Tarih: ${DateFormat('dd.MM.yyyy').format(item.tarih)}'),
                      if (item.faturaNo != null && item.faturaNo!.isNotEmpty)
                        pw.Text('Fatura No: ${item.faturaNo}'),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 30),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: pw.BoxDecoration(color: colors),
                data: [
                  ['Açıklama', 'Kategori', 'Birim Fiyat', 'Miktar', 'Toplam'],
                  [
                    item.aciklama.isEmpty ? item.tur : item.aciklama,
                    item.kategori,
                    '${item.birimFiyat.toStringAsFixed(2)} TL',
                    item.miktar.toString(),
                    '${item.toplam.toStringAsFixed(2)} TL',
                  ],
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    if (isGelir && gelir.pesinat != null && gelir.pesinat! > 0) ...[
                      pw.Text('PEŞİNAT: ${formatSayi(gelir.pesinat!)} TL',
                          style: pw.TextStyle(color: PdfColors.grey700)),
                      pw.Text(
                          'KALAN: ${formatSayi(gelir.toplam - gelir.pesinat!)} TL',
                          style: pw.TextStyle(color: PdfColors.grey700)),
                      pw.SizedBox(height: 5),
                    ],
                    if (showContractInfo) ...[
                      pw.Text(
                          'SÖZLEŞME TUTARI: ${formatSayi(isGelir ? gelir.sozlesmeTutari! : gider!.sozlesmeTutari!)} TL',
                          style: pw.TextStyle(color: PdfColors.grey700)),
                      pw.Text('TOPLAM HAKEDİŞ: ${formatSayi(hakedis)} TL',
                          style: pw.TextStyle(color: PdfColors.grey700)),
                      pw.Text('KALAN BAKİYE: ${formatSayi(kalan)} TL',
                          style: pw.TextStyle(
                              color: kalan <= 0
                                  ? PdfColors.green
                                  : PdfColors.red)),
                      pw.SizedBox(height: 5),
                    ],
                    pw.Text(
                      '${showContractInfo ? (isGelir ? "BU TAHSİLAT" : "BU ÖDEME") : "GENEL TOPLAM"}: ${item.toplam.toStringAsFixed(2)} TL',
                      style: pw.TextStyle(
                          fontSize: 16, fontWeight: pw.FontWeight.bold),
>>>>>>> fcc10c9891c0739bba374397f57d33b07bede99e
                    ),
                  ],
                ),
              ),
<<<<<<< HEAD
            ],
          ),
          pw.SizedBox(height: 24),

          // Özet Tablosu
          pw.Container(
            width: 250,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              border: pw.Border.all(color: primaryColor, width: 1),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  "Özet Tablosu",
                  style: pw.TextStyle(
                    color: primaryColor,
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 8),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("Toplam Gelir:", style: pw.TextStyle(fontSize: 12)),
                    pw.Text(
                      formatCurrency.format(totalIncome),
                      style: pw.TextStyle(
                        color: PdfColors.green700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 4),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text("Toplam Gider:", style: pw.TextStyle(fontSize: 12)),
                    pw.Text(
                      formatCurrency.format(totalExpense),
                      style: pw.TextStyle(
                        color: PdfColors.red700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                pw.Divider(color: PdfColors.grey400),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      "Net Bakiye:",
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      formatCurrency.format(netProfit),
                      style: pw.TextStyle(
                        color: netProfit >= 0
                            ? PdfColors.green700
                            : PdfColors.red700,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf;
=======
              if (isGelir && gelir.taksitler != null && gelir.taksitler!.isNotEmpty) ...[
                pw.SizedBox(height: 30),
                pw.Text('Ödeme Planı / Taksitler', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 10),
                pw.TableHelper.fromTextArray(
                  headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                  headerDecoration: pw.BoxDecoration(color: PdfColors.grey700),
                  data: [
                    ['Vade Tarihi', 'Açıklama', 'Miktar', 'Durum'],
                    ...gelir.taksitler!.map((t) => [
                      DateFormat('dd.MM.yyyy').format(t.vadeTarihi),
                      t.id.startsWith('p_') ? 'Peşinat' : 'Taksit',
                      '${t.miktar.toStringAsFixed(2)} TL',
                      t.odendiMi ? 'ÖDENDİ' : 'BEKLİYOR',
                    ]),
                  ],
                ),
              ],
              pw.Spacer(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    children: [
                      pw.Text('Teslim Eden'),
                      pw.SizedBox(height: 40),
                      pw.Text('_________________'),
                    ],
                  ),
                  pw.Column(
                    children: [
                      pw.Text('Teslim Alan'),
                      pw.SizedBox(height: 40),
                      pw.Text('_________________'),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Center(
                child: pw.Text(
                  'Bu belge dijital olarak Dallas İnşaat Takip Sistemi tarafından oluşturulmuştur.',
                  style: pw.TextStyle(fontSize: 8, color: PdfColors.grey),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: '${projectName}_${isGelir ? "Gelir" : "Gider"}_${isGelir ? gelir.id : gider!.id}.pdf',
    );
>>>>>>> fcc10c9891c0739bba374397f57d33b07bede99e
  }
}
