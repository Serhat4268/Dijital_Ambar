import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  // WebView ve yerel ağ servislerinin sağlıklı çalışması için motoru başlatıyoruz
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DijitalAmbarApp());
}

class DijitalAmbarApp extends StatelessWidget {
  const DijitalAmbarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Akıllı Raf Sistemi',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blueAccent, 
          brightness: Brightness.dark
        ),
        useMaterial3: true,
      ),
      home: const UcBoyutluRafEkrani(),
    );
  }
}

class UcBoyutluRafEkrani extends StatefulWidget {
  const UcBoyutluRafEkrani({super.key});

  @override
  State<UcBoyutluRafEkrani> createState() => _UcBoyutluRafEkraniState();
}

class _UcBoyutluRafEkraniState extends State<UcBoyutluRafEkrani> {
  late final WebViewController _controller;
  bool _isPageLoading = true;
  HttpServer? _server; // Python'ı dinleyecek yerel sunucumuz

  @override
  void initState() {
    super.initState();
    
    // WebView yapılandırması
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0A0A14))
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (WebResourceError error) {
            debugPrint("WebView Hatası: ${error.description}");
          },
          onPageFinished: (String url) {
            if (mounted) {
              setState(() {
                _isPageLoading = false;
              });
            }
          },
        ),
      )
      ..loadFlutterAsset('assets/index.html');

    // 🚀 SAHA KOMUTANI BAĞLANTISI: Yerel HTTP sunucusunu ayağa kaldırıyoruz
    _startLocalServer();
  }

  // Python'dan (Saha Komutanı) gelen verileri dinleyen fonksiyon
  void _startLocalServer() async {
    try {
      // Tüm yerel ağ arayüzlerini ve 8080 portunu dinlemeye alıyoruz
      _server = await HttpServer.bind(InternetAddress.anyIPv4, 8080);
      debugPrint("Saha Komutanı Dinleniyor: Port 8080 aktif, emir bekleniyor.");

      await for (HttpRequest request in _server!) {
        if (request.method == 'POST' && request.uri.path == '/api/update-shelf') {
          // Gelen JSON paketini oku
          final content = await utf8.decoder.bind(request).join();
          final data = jsonDecode(content);

          // Paket içinden koordinat ve durum bilgilerini ayıkla
          final int row = data['row'];
          final int col = data['col'];
          final String status = data['status'];

          debugPrint("Sensör Emri Geldi -> Satır: $row, Sütun: $col, Durum: $status");

          // JavaScript dünyasına nokta atışı emri gönder
          // index.html içindeki "window.updateSpecificProduct" fonksiyonunu tetikler
          _controller.runJavaScript('window.updateSpecificProduct($row, $col, "$status");');

          // Python'a "Emir alındı ve uygulandı" yanıtı dön
          request.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({"message": "Raf guncellendi"}))
            ..close();
        } else {
          // Hatalı istekleri reddet
          request.response
            ..statusCode = HttpStatus.notFound
            ..close();
        }
      }
    } catch (e) {
      debugPrint("Sunucu Başlatma Hatası: $e");
    }
  }

  // Manuel test için eski rastgele yenileme fonksiyonun (floating buton için kaldı)
  void _stoklariYenile() {
    _controller.runJavaScript('window.refreshStock();');
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Stoklar rastgele güncellendi!"),
        duration: Duration(milliseconds: 800),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }

  @override
  void dispose() {
    _server?.close(); // Uygulama kapanırken portu serbest bırakıyoruz
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Akıllı Raf",
          style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.layers_clear),
            onPressed: () => _controller.reload(),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isPageLoading)
            const Center(
              child: CircularProgressIndicator(color: Colors.blueAccent),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _stoklariYenile,
        label: const Text("Manuel Simülasyon"),
        icon: const Icon(Icons.casino),
        backgroundColor: Colors.blueAccent.withValues(alpha: 0.9),
      ),
    );
  }
}