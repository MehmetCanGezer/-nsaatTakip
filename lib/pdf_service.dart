import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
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
                    ),
                  ],
                ),
              ),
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
  }
}
