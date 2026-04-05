import 'package:flutter/material.dart';

void main() {
  runApp(const InsaatUygulamasi());
}

class InsaatUygulamasi extends StatelessWidget {
  const InsaatUygulamasi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'İnşaat Takip',
      theme: ThemeData(primarySwatch: Colors.indigo, useMaterial3: true),
      home: const InsaatAnaSayfa(),
    );
  }
}

class InsaatAnaSayfa extends StatelessWidget {
  const InsaatAnaSayfa({super.key});

  final List<String> projeler = const [
    "Önsa1",
    "Önsa2",
    "Önsa3",
    "Önsa4",
    "Önsa5",
    "Önsa6",
    "Önsa7",
    "Önsa8",
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("🏢 İnşaat Gelir-Gider Paneli"),
        centerTitle: true,
        elevation: 4,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            crossAxisSpacing: 20,
            mainAxisSpacing: 20,
            childAspectRatio: 1.2,
          ),
          itemCount: projeler.length,
          itemBuilder: (context, index) {
            return InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (c) => ProjeDetay(projeAdi: projeler[index]),
                ),
              ),
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    image: DecorationImage(
                      image: NetworkImage(
                        "https://picsum.photos/400/300?sig=$index",
                      ),
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(
                        Colors.black.withAlpha(120),
                        BlendMode.darken,
                      ),
                    ),
                  ),
                  child: Center(
                    child: Text(
                      projeler[index],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ProjeDetay extends StatefulWidget {
  final String projeAdi;
  const ProjeDetay({super.key, required this.projeAdi});

  @override
  State<ProjeDetay> createState() => _ProjeDetayState();
}

class _ProjeDetayState extends State<ProjeDetay> {
  double toplamGelir = 0;
  double toplamGider = 0;

  @override
  Widget build(BuildContext context) {
    double sonuc = toplamGelir - toplamGider;
    bool kardaMi = sonuc >= 0;

    return Scaffold(
      appBar: AppBar(title: Text("${widget.projeAdi} - Detay Analizi")),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(30),
            color: kardaMi ? Colors.green.shade50 : Colors.red.shade50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ozetKart("TOPLAM GELİR", "$toplamGelir TL", Colors.green),
                _ozetKart("TOPLAM GİDER", "$toplamGider TL", Colors.red),
                _ozetKart(
                  "NET DURUM",
                  "${sonuc.abs()} TL",
                  kardaMi ? Colors.blue : Colors.orange,
                  altMetin: kardaMi ? "KARDA" : "ZARARDA",
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(child: _listeBolumu("GİDERLER", Colors.red)),
                const VerticalDivider(width: 1),
                Expanded(child: _listeBolumu("GELİRLER", Colors.green)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ozetKart(
    String baslik,
    String deger,
    Color renk, {
    String? altMetin,
  }) {
    return Column(
      children: [
        Text(
          baslik,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.grey[700],
          ),
        ),
        Text(
          deger,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: renk,
          ),
        ),
        if (altMetin != null)
          Text(
            altMetin,
            style: TextStyle(fontWeight: FontWeight.bold, color: renk),
          ),
      ],
    );
  }

  Widget _listeBolumu(String baslik, Color renk) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                baslik,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: renk,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _ekleDialog(baslik),
                icon: const Icon(Icons.add),
                style: ElevatedButton.styleFrom(
                  backgroundColor: renk,
                  foregroundColor: Colors.white,
                ),
                label: const Text("Ekle"),
              ),
            ],
          ),
          const Divider(),
          // Hatalı olan const buradaydı, tamamen temizlendi:
          Expanded(
            child: ListView(
              children: const [
                ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text("Henüz kayıt girilmedi."),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _ekleDialog(String baslik) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("$baslik Kaydı"),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: "Tür"),
                items: ["Demir", "Beton", "Maaş", "Satış", "Hakediş"]
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (v) {},
              ),
              const TextField(
                decoration: InputDecoration(labelText: "Miktar (TL)"),
                keyboardType: TextInputType.number,
              ),
              TextField(
                decoration: const InputDecoration(labelText: "Tarih"),
                controller: TextEditingController(
                  text: DateTime.now().toString().split(' ')[0],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Vazgeç"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Kaydet"),
          ),
        ],
      ),
    );
  }
}
