
const { setGlobalOptions } = require("firebase-functions");
const {
  onCall,
  HttpsError,
} = require("firebase-functions/v2/https");

const { initializeApp } = require("firebase-admin/app");
const {
  getFirestore,
  FieldValue,
} = require("firebase-admin/firestore");

// Inisialisasi Firebase Admin.
initializeApp();

const db = getFirestore();

// Membatasi jumlah instance fungsi.
setGlobalOptions({
  maxInstances: 10,
});

// Validasi QR dan pencatatan absensi masuk.
exports.validateCheckIn = onCall(async (request) => {
  // 1. Memastikan peserta sudah login.
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Silakan login terlebih dahulu."
    );
  }

  const data = request.data || {};

  const app = data.app;
  const eventId = data.eventId;
  const sessionId = data.sessionId;
  const jenis = data.jenis;
  const token = data.token;

  // 2. Memeriksa kelengkapan data QR.
  if (
    app !== "SeminarAttend" ||
    typeof eventId !== "string" ||
    !/^[A-Za-z0-9_-]{1,128}$/.test(eventId) ||
    typeof sessionId !== "string" ||
    typeof token !== "string" ||
    token.length !== 22 ||
    (jenis !== "masuk" && jenis !== "pulang") ||
    sessionId !== `${eventId}_${jenis}`
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Data QR Code tidak valid."
    );
  }

  // UID diambil langsung dari autentikasi Firebase.
  const uid = request.auth.uid;

  const userRef = db.collection("users").doc(uid);
  const eventRef = db.collection("events").doc(eventId);
  const sessionRef = db.collection("qrSessions").doc(sessionId);

  // ID terpisah untuk absensi masuk dan pulang.
  const attendanceId = `${eventId}_${uid}_${jenis}`;
  const attendanceRef = db.collection("attendance").doc(attendanceId);

  // Referensi dokumen absensi masuk (untuk validasi saat absen pulang)
  const attendanceMasukId = `${eventId}_${uid}_masuk`;
  const attendanceMasukRef = db.collection("attendance").doc(attendanceMasukId);

  // 3. Memeriksa data menggunakan transaksi Firestore.
  return db.runTransaction(async (transaction) => {
    // SEMUA pembacaan harus dilakukan sebelum penulisan
    const userSnapshot = await transaction.get(userRef);
    const eventSnapshot = await transaction.get(eventRef);
    const sessionSnapshot = await transaction.get(sessionRef);
    const attendanceSnapshot = await transaction.get(attendanceRef);

    // Jika jenisnya pulang, kita juga perlu membaca dokumen absensi masuk
    let attendanceMasukSnapshot = null;
    if (jenis === "pulang") {
      attendanceMasukSnapshot = await transaction.get(attendanceMasukRef);
    }

    // Memastikan profil pengguna tersedia.
    if (!userSnapshot.exists) {
      throw new HttpsError(
        "permission-denied",
        "Profil pengguna tidak ditemukan."
      );
    }

    const userData = userSnapshot.data();

    if (userData.role !== "peserta") {
      throw new HttpsError(
        "permission-denied",
        "Hanya peserta yang dapat melakukan absensi."
      );
    }

    // 4. Memeriksa acara.
    if (!eventSnapshot.exists) {
      throw new HttpsError(
        "not-found",
        "Acara tidak ditemukan."
      );
    }

    const eventData = eventSnapshot.data();

    if (
      eventData.status !== "berlangsung" ||
      eventData.eventId !== eventId
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Acara tidak sedang berlangsung."
      );
    }

    // 5. Memeriksa sesi QR.
    if (!sessionSnapshot.exists) {
      throw new HttpsError(
        "not-found",
        "Sesi QR tidak ditemukan."
      );
    }

    const session = sessionSnapshot.data();

    if (
      session.status !== "aktif" ||
      session.eventId !== eventId ||
      session.sessionId !== sessionId ||
      session.jenis !== jenis
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Sesi QR tidak aktif atau tidak sesuai."
      );
    }

    // 6. Memeriksa waktu penerbitan token.
    const issuedAt = session.issuedAt;

    if (
      !issuedAt ||
      typeof issuedAt.toMillis !== "function"
    ) {
      throw new HttpsError(
        "failed-precondition",
        "Waktu penerbitan token tidak valid."
      );
    }

    const elapsedMs = Date.now() - issuedAt.toMillis();

    if (elapsedMs < 0) {
      throw new HttpsError(
        "failed-precondition",
        "Waktu penerbitan QR tidak valid."
      );
    }

    // Token terbaru berlaku maksimal 45 detik.
    const currentTokenValid =
      token === session.token &&
      elapsedMs <= 45 * 1000;

    // Token sebelumnya mendapat toleransi 15 detik.
    const previousTokenValid =
      token === session.tokenSebelumnya &&
      elapsedMs <= 15 * 1000;

    if (!currentTokenValid && !previousTokenValid) {
      throw new HttpsError(
        "permission-denied",
        "QR Code sudah kedaluwarsa atau token tidak valid."
      );
    }

    // 7. Validasi Syarat Absensi (Masuk vs Pulang)
    if (jenis === "masuk") {
      // Mencegah absensi masuk ganda.
      if (attendanceSnapshot.exists) {
        throw new HttpsError(
          "already-exists",
          "Kamu sudah melakukan absensi masuk pada acara ini."
        );
      }
    } else if (jenis === "pulang") {
      // Wajib memiliki absensi masuk terlebih dahulu
      if (!attendanceMasukSnapshot.exists) {
        throw new HttpsError(
          "failed-precondition",
          "Kamu belum melakukan absensi masuk. Tidak dapat melakukan absensi pulang."
        );
      }

      // Mencegah absensi pulang ganda.
      if (attendanceSnapshot.exists) {
        throw new HttpsError(
          "already-exists",
          "Kamu sudah melakukan absensi pulang pada acara ini."
        );
      }
    }

    // 8. Mencatat kehadiran menggunakan waktu server.
    transaction.create(attendanceRef, {
      attendanceId: attendanceId,
      eventId: eventId,
      userId: uid,
      jenis: jenis,
      sessionId: sessionId,
      status: "hadir",
      waktuAbsen: FieldValue.serverTimestamp(),
    });

    return {
      success: true,
      message: `Absensi ${jenis} berhasil dicatat.`,
      attendanceId: attendanceId,
      eventId: eventId,
      jenis: jenis,
    };
  });
});

// Rekapitulasi Kehadiran khusus Admin
exports.getAdminAttendanceRecap = onCall(async (request) => {
  // 1. Memastikan pengguna sudah login.
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Silakan login terlebih dahulu."
    );
  }

  const uid = request.auth.uid;

  // 2. Verifikasi otoritas menggunakan Admin SDK
  const userRef = db.collection("users").doc(uid);
  const userSnapshot = await userRef.get();

  if (!userSnapshot.exists) {
    throw new HttpsError(
      "permission-denied",
      "Profil pengguna tidak ditemukan."
    );
  }

  const userData = userSnapshot.data();

  if (userData.role !== "admin") {
    throw new HttpsError(
      "permission-denied",
      "Akses ditolak. Anda tidak memiliki izin Admin."
    );
  }

  const data = request.data || {};
  const eventId = data.eventId;

  if (typeof eventId !== "string" || !eventId) {
    throw new HttpsError(
      "invalid-argument",
      "ID acara tidak valid atau tidak disertakan."
    );
  }

  // 3. Mengambil data acara untuk konfirmasi.
  const eventRef = db.collection("events").doc(eventId);
  const eventSnapshot = await eventRef.get();

  if (!eventSnapshot.exists) {
    throw new HttpsError(
      "not-found",
      "Acara yang dicari tidak ditemukan."
    );
  }

  // 4. Mengambil seluruh peserta.
  const pesertaSnapshot = await db.collection("users")
    .where("role", "==", "peserta")
    .get();

  // 5. Mengambil seluruh data absensi untuk acara ini.
  const attendanceSnapshot = await db.collection("attendance")
    .where("eventId", "==", eventId)
    .get();

  // Memetakan absensi berdasarkan User ID untuk pencocokan.
  // Struktur: { "UID": { masuk: Date, pulang: Date } }
  const attendanceMap = {};

  attendanceSnapshot.forEach((doc) => {
    const attData = doc.data();
    const userId = attData.userId;
    const jenis = attData.jenis;

    if (!attendanceMap[userId]) {
      attendanceMap[userId] = { masuk: null, pulang: null };
    }

    // Konversi Firestore Timestamp ke ISO String agar aman diparsing oleh Flutter
    if (attData.waktuAbsen) {
      attendanceMap[userId][jenis] = attData.waktuAbsen.toDate().toISOString();
    }
  });

  // 6. Menyusun rekapitulasi data.
  const participants = [];
  const stats = {
    totalPeserta: 0,
    sudahMasuk: 0,
    sudahPulang: 0,
    belumMasuk: 0,
    belumPulang: 0,
  };

  pesertaSnapshot.forEach((doc) => {
    const pData = doc.data();
    stats.totalPeserta++;

    const att = attendanceMap[pData.userId] || { masuk: null, pulang: null };

    if (att.masuk) stats.sudahMasuk++;
    if (att.pulang) stats.sudahPulang++;

    let status = "Belum Hadir";

    if (att.masuk && !att.pulang) {
      status = "Sudah Masuk, Belum Pulang";
      stats.belumPulang++;
    } else if (att.masuk && att.pulang) {
      status = "Kehadiran Lengkap";
    }

    participants.push({
      userId: pData.userId,
      nama: pData.nama,
      email: pData.email,
      waktuMasuk: att.masuk,
      waktuPulang: att.pulang,
      status: status
    });
  });

  stats.belumMasuk = stats.totalPeserta - stats.sudahMasuk;

  // 7. Mengembalikan format JSON bersih ke Admin.
  return {
    success: true,
    event: {
      eventId: eventSnapshot.id,
      namaAcara: eventSnapshot.data().namaAcara,
    },
    statistics: stats,
    participants: participants,
  };
});

// Riwayat Kehadiran khusus Peserta
exports.getParticipantHistory = onCall(async (request) => {
  // 1. Memastikan pengguna sudah login.
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Silakan login terlebih dahulu."
    );
  }

  // 2. Gunakan HANYA request.auth.uid (mencegah peserta melihat data peserta lain)
  const uid = request.auth.uid;

  // 3. Verifikasi otoritas menggunakan Admin SDK
  const userRef = db.collection("users").doc(uid);
  const userSnapshot = await userRef.get();

  if (!userSnapshot.exists) {
    throw new HttpsError(
      "permission-denied",
      "Profil pengguna tidak ditemukan."
    );
  }

  const userData = userSnapshot.data();

  // Memastikan hanya peserta yang boleh mengakses riwayat dirinya
  if (userData.role !== "peserta") {
    throw new HttpsError(
      "permission-denied",
      "Hanya peserta yang dapat melihat riwayat absensi ini."
    );
  }

  // 4. Mengambil seluruh data absensi milik peserta yang sedang login
  const attendanceSnapshot = await db.collection("attendance")
    .where("userId", "==", uid)
    .get();

  // Struktur pengelompokan riwayat per Acara
  // { eventId: { masuk: Date, pulang: Date, eventId: string } }
  const historyMap = {};
  const eventIdsToFetch = new Set();

  attendanceSnapshot.forEach((doc) => {
    const attData = doc.data();
    const eId = attData.eventId;
    const jenis = attData.jenis;

    if (!historyMap[eId]) {
      historyMap[eId] = { eventId: eId, masuk: null, pulang: null };
      eventIdsToFetch.add(eId);
    }

    // Konversi Firestore Timestamp ke format String ISO
    if (attData.waktuAbsen) {
      historyMap[eId][jenis] = attData.waktuAbsen.toDate().toISOString();
    }
  });

  // Jika belum pernah absen sama sekali, kembalikan array kosong
  if (eventIdsToFetch.size === 0) {
    return {
      success: true,
      history: []
    };
  }

  // 5. Mengambil informasi Nama & Tanggal Acara berdasarkan eventId yang dikumpulkan
  const historyList = [];
  const eventPromises = [];

  eventIdsToFetch.forEach((eId) => {
    eventPromises.push(db.collection("events").doc(eId).get());
  });

  const eventSnapshots = await Promise.all(eventPromises);

  // 6. Menyusun list riwayat akhir
  eventSnapshots.forEach((eSnap) => {
    if (eSnap.exists) {
      const eData = eSnap.data();
      const eId = eSnap.id;
      const attInfo = historyMap[eId];

      let statusKehadiran = "Belum Hadir";
      if (attInfo.masuk && !attInfo.pulang) {
        statusKehadiran = "Sudah Masuk, Belum Pulang";
      } else if (attInfo.masuk && attInfo.pulang) {
        statusKehadiran = "Kehadiran Lengkap";
      }

      historyList.push({
        eventId: eId,
        namaAcara: eData.namaAcara,
        // Menyimpan tanggal acara dalam ISO string jika ada
        tanggalAcara: eData.tanggal ? eData.tanggal.toDate().toISOString() : null,
        waktuMasuk: attInfo.masuk,
        waktuPulang: attInfo.pulang,
        status: statusKehadiran
      });
    }
  });

  // Mengurutkan riwayat berdasarkan waktu absen masuk terbaru
  historyList.sort((a, b) => {
    const dateA = a.waktuMasuk ? new Date(a.waktuMasuk).getTime() : 0;
    const dateB = b.waktuMasuk ? new Date(b.waktuMasuk).getTime() : 0;
    return dateB - dateA;
  });

  return {
    success: true,
    history: historyList
  };
});

// Check-in Manual Khusus Admin
exports.adminManualCheckIn = onCall(async (request) => {
  // 1. Memastikan Admin sudah login.
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Silakan login terlebih dahulu."
    );
  }

  const adminUid = request.auth.uid;

  // 2. Verifikasi Otoritas Admin
  const adminRef = db.collection("users").doc(adminUid);
  const adminSnapshot = await adminRef.get();

  if (!adminSnapshot.exists || adminSnapshot.data().role !== "admin") {
    throw new HttpsError(
      "permission-denied",
      "Akses ditolak. Fitur ini khusus untuk Admin."
    );
  }

  const data = request.data || {};
  const eventId = data.eventId;
  const targetUserId = data.userId;
  const jenis = data.jenis;
  const alasan = data.alasan;

  // 3. Validasi Parameter
  if (
    typeof eventId !== "string" || !eventId ||
    typeof targetUserId !== "string" || !targetUserId ||
    (jenis !== "masuk" && jenis !== "pulang") ||
    typeof alasan !== "string" || !alasan.trim()
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Data tidak lengkap atau format tidak valid. Pastikan alasan disertakan."
    );
  }

  const eventRef = db.collection("events").doc(eventId);
  const targetUserRef = db.collection("users").doc(targetUserId);
  const attendanceId = `${eventId}_${targetUserId}_${jenis}`;
  const attendanceRef = db.collection("attendance").doc(attendanceId);
  const attendanceMasukId = `${eventId}_${targetUserId}_masuk`;
  const attendanceMasukRef = db.collection("attendance").doc(attendanceMasukId);

  // 4. Proses Transaksi
  return db.runTransaction(async (transaction) => {
    // Semua pembacaan harus dilakukan pertama kali
    const eventSnapshot = await transaction.get(eventRef);
    const targetUserSnapshot = await transaction.get(targetUserRef);
    const attendanceSnapshot = await transaction.get(attendanceRef);

    let attendanceMasukSnapshot = null;
    if (jenis === "pulang") {
      attendanceMasukSnapshot = await transaction.get(attendanceMasukRef);
    }

    if (!eventSnapshot.exists) {
      throw new HttpsError("not-found", "Acara tidak ditemukan.");
    }

    const eventData = eventSnapshot.data();
    if (eventData.status !== "berlangsung") {
      throw new HttpsError("failed-precondition", "Acara tidak sedang berlangsung. Tidak dapat check-in.");
    }

    if (!targetUserSnapshot.exists || targetUserSnapshot.data().role !== "peserta") {
      throw new HttpsError("not-found", "Peserta tidak ditemukan atau role tidak valid.");
    }

    // Validasi Kehadiran
    if (jenis === "masuk") {
      if (attendanceSnapshot.exists) {
        throw new HttpsError("already-exists", "Peserta sudah melakukan absensi masuk.");
      }
    } else if (jenis === "pulang") {
      if (!attendanceMasukSnapshot.exists) {
        throw new HttpsError("failed-precondition", "Peserta belum absensi masuk, tidak bisa dipulangkan.");
      }
      if (attendanceSnapshot.exists) {
        throw new HttpsError("already-exists", "Peserta sudah melakukan absensi pulang.");
      }
    }

    // 5. Menyimpan Data Manual
    transaction.create(attendanceRef, {
      attendanceId: attendanceId,
      eventId: eventId,
      userId: targetUserId,
      jenis: jenis,
      sessionId: "MANUAL",
      status: "hadir",
      waktuAbsen: FieldValue.serverTimestamp(),
      isManual: true,
      alasanManual: alasan.trim(),
      diinputOleh: adminUid
    });

    return {
      success: true,
      message: `Absensi manual ${jenis} berhasil dicatat.`,
      attendanceId: attendanceId
    };
  });
});
