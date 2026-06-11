import serial
import time
import requests

# ─── AYARLAR ────────────────────────────────────────────────────────────────
# Aygıt Yöneticisinde beliren COM portunu yaz (Örn: "COM3" veya "COM5")
SERIAL_PORT = "COM13"  
BAUD_RATE = 115200

# Sensörün takip ettiği koordinat (1. Raf, 1. Göz)
TARGET_ROW = 0  
TARGET_COL = 0  

# Mesafe Eşiği (cm) -> 15 cm altı DOLU, üstü BOS
DISTANCE_THRESHOLD = 15.0  

FLUTTER_API_URL = "http://10.0.2.2:8080/api/update-shelf"

# ─── BAĞLANTIYI BAŞLAT ──────────────────────────────────────────────────────
try:
    ser = serial.Serial(SERIAL_PORT, BAUD_RATE, timeout=1)
    print("====================================================")
    print(f"Saha Komutanı GERÇEK SENSÖR Modunda Devrede!")
    print(f"Port: {SERIAL_PORT} dinleniyor...")
    print("====================================================")
except Exception as e:
    print(f"Hata: {SERIAL_PORT} portuna bağlanılamadı!")
    print("Kabloyu veya Port numarasını kontrol edin Paşam.")
    exit()

son_durum = "BOS"

# ─── ANA DÖNGÜ ──────────────────────────────────────────────────────────────
try:
    while True:
        if ser.in_waiting > 0:
            try:
                line = ser.readline().decode('utf-8').strip()
                
                if "Mesafe:" in line:
                    distance = float(line.split(":")[1].replace("cm", "").strip())
                    
                    # Gerçek veri kontrolü
                    yeni_durum = "DOLU" if distance < DISTANCE_THRESHOLD else "BOS"
                    
                    if yeni_durum != son_durum:
                        son_durum = yeni_durum
                        print(f"[LOG] Gerçek Sensör Algıladı: {distance} cm -> Durum: {son_durum}")
                        
                        payload = {
                            "row": TARGET_ROW,
                            "col": TARGET_COL,
                            "status": son_durum
                        }
                        
                        try:
                            requests.post(FLUTTER_API_URL, json=payload, timeout=2)
                            print(f"[BAŞARILI] Veri Flutter'a iletildi: {payload}")
                        except:
                            print("[HATA] Flutter'a ulaşılamadı!")
            except:
                pass
        time.sleep(0.1)

except KeyboardInterrupt:
    print("\nPort kapatılıyor, esen kalın Paşam.")
    ser.close()