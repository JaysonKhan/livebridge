// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Uzbek (`uz`).
class AppLocalizationsUz extends AppLocalizations {
  AppLocalizationsUz([String locale = 'uz']) : super(locale);

  @override
  String get cancel => 'Bekor qilish';

  @override
  String get confirm => 'Tasdiqlash';

  @override
  String get refresh => 'Yangilash';

  @override
  String get copied => 'Nusxalandi';

  @override
  String get delete => 'O\'chirish';

  @override
  String get notSelected => 'Tanlanmagan';

  @override
  String get dismissError => 'Xatoni yopish';

  @override
  String get dismissNotice => 'Xabarni yopish';

  @override
  String get languagePickerTooltip => 'Interfeys tili';

  @override
  String get mockBanner => 'SINOV REJIMI — sinov ovozlari va namuna matn, haqiqiy tarjima emas';

  @override
  String get bypassBanner => 'BYPASS — haqiqiy mikrofoningiz qo\'ng\'iroqqa tarjimasiz uzatilmoqda';

  @override
  String get errorSessionEnded => '(sessiya tugadi)';

  @override
  String get errProviderUnavailable => 'Tarjima yoki ovoz xizmati hozir mavjud emas.';

  @override
  String get errTranslationFailed => 'Gapni tarjima qilib bo\'lmadi.';

  @override
  String get errTranslationRejected => 'Tarjima yaroqsiz chiqdi, shuning uchun ovoz chiqarilmadi.';

  @override
  String get errTtsFailed => 'Gapni ovozga aylantirib bo\'lmadi.';

  @override
  String get errCaptureBacklog => 'Ovoz qayta ishlashdan tezroq to\'planib qolmoqda.';

  @override
  String get errCaptureOverflow => 'Qayta ishlash ulgurmagani uchun ovozning bir qismi tashlab yuborildi.';

  @override
  String get errSynthesisCongested => 'Ovoz xizmati band; nutq kechikishi mumkin.';

  @override
  String get errPlaybackOverflow => 'Ijroni kutayotgan ovoz juda ko\'p; bir qismi o\'tkazib yuborildi.';

  @override
  String get errSourceGone => 'Uchrashuv ilovasi ovoz chiqarishni to\'xtatdi yoki yopildi.';

  @override
  String get errDeviceRemoved => 'Audio qurilma uzildi.';

  @override
  String get errDeviceOpen =>
      'Audio qurilmani ochib bo\'lmadi. U ulanganini va boshqa dastur uni band qilmaganini tekshiring.';

  @override
  String errDeviceVirtualMic(String name) {
    return '\"$name\" virtual mikrofonini ochib bo\'lmadi. Unga boshqa dastur ovoz chiqarmayotganini tekshiring: uchrashuv ilovasida karnay sifatida naushnigingiz tanlangan bo\'lsin.';
  }

  @override
  String errDeviceHeadphones(String name) {
    return '\"$name\" naushnigini ochib bo\'lmadi. U ulanganini va boshqa dastur uni band qilmaganini tekshiring.';
  }

  @override
  String errDeviceMicrophone(String name) {
    return '\"$name\" mikrofonini ochib bo\'lmadi. U ulanganini va boshqa dastur uni band qilmaganini tekshiring.';
  }

  @override
  String get errGatewayUnreachable => 'Gateway\'ga ulanib bo\'lmadi. Gateway manzilini va internetni tekshiring.';

  @override
  String get errServiceUnreachable => 'Xizmatga ulanib bo\'lmadi. Internet aloqasini tekshiring.';

  @override
  String get errUnauthorized =>
      'Gateway kirish tokenini qabul qilmadi. Uni tekshiring: ulanish yonidagi «O\'zgartirish» tugmasini bosing.';

  @override
  String get errSessionLimit => 'Gateway sessiyalar chegarasiga yetdi. Keyinroq urinib ko\'ring.';

  @override
  String get errSessionExpired => 'Sessiya muddati tugadi. Yangisini boshlang.';

  @override
  String get errNoVirtualMic => 'Virtual mikrofon (BlackHole 2ch) topilmadi.';

  @override
  String get errNoVirtualMicWindows => 'Virtual mikrofon (VB-CABLE) topilmadi.';

  @override
  String get errNoHeadphones => 'Tanlangan naushnik topilmadi.';

  @override
  String get errNoMicrophone => 'Tanlangan mikrofon topilmadi.';

  @override
  String get errUnsafeRoute => 'Xavfli audio yo\'nalish rad etildi: mikrofon yoki naushnik virtual qurilma.';

  @override
  String get errAccountsUnavailable => 'Hisob xizmatiga ulanib bo\'lmadi. Internet aloqasini tekshiring.';

  @override
  String get errBadRequest => 'Gateway sessiya so\'rovini qabul qilmadi.';

  @override
  String get errBadRequestKeys =>
      'Xizmat kalitlaringiz formatini qabul qilmadi. Ularni tekshiring: ulanish yonidagi «O\'zgartirish» tugmasini bosing.';

  @override
  String get errRateLimited => 'Urinishlar juda ko\'p. Bir daqiqa kutib, qayta urinib ko\'ring.';

  @override
  String get errSettingsFailed => 'Sozlamalarni saqlab bo\'lmadi. Qayta urinib ko\'ring.';

  @override
  String get errGatewayError => 'Gateway\'da xatolik yuz berdi. Birozdan so\'ng qayta urinib ko\'ring.';

  @override
  String get errSignInRefused => 'Xizmat hisobingizga kirishni qabul qilmadi. Keyinroq urinib ko\'ring.';

  @override
  String get errServiceRefused => 'Xizmat sessiyani rad etdi. Keyinroq urinib ko\'ring.';

  @override
  String get blockChooseMic => 'Mikrofonni tanlang.';

  @override
  String blockMicIsVirtual(String device) {
    return 'Xavfli yo\'nalish: mikrofon virtual mikrofon bilan bir xil qurilma ($device). Haqiqiy mikrofoningizni tanlang.';
  }

  @override
  String blockMicIsCable(String device) {
    return 'Xavfli yo\'nalish: mikrofon virtual kabel ($device), tarjima qo\'ng\'iroqqa qaytib keladi. Haqiqiy mikrofoningizni tanlang.';
  }

  @override
  String get blockChooseHeadphones => 'Naushnikni tanlang.';

  @override
  String blockHeadphonesVirtual(String device) {
    return 'Xavfli yo\'nalish: naushnik virtual qurilma ($device). Haqiqiy naushnikni tanlang.';
  }

  @override
  String get blockBidirectionalNeedsVirtual =>
      'Ikki tomonlama ovoz uchun virtual mikrofon (BlackHole 2ch) kerak, u o\'rnatilmagan.';

  @override
  String get blockBidirectionalNeedsVirtualWindows =>
      'Ikki tomonlama ovoz uchun virtual mikrofon (VB-CABLE) kerak, u o\'rnatilmagan.';

  @override
  String get blockIncomingNeedsSource => 'Kiruvchi ovoz uchun uchrashuv ilovasini tanlang.';

  @override
  String get blockSameLanguages => 'Ikki xil til tanlang.';

  @override
  String blockKeytermsTooMany(int count, int length, int total) {
    return 'Nomlar va atamalar juda ko\'p: ko\'pi bilan $count ta, har biri $length belgigacha, jami $total belgi.';
  }

  @override
  String get blockEnterGateway => 'Gateway manzilini kiriting: ulanish yonidagi «O\'zgartirish» tugmasini bosing.';

  @override
  String get blockEnterToken => 'Kirish tokenini kiriting: ulanish yonidagi «O\'zgartirish» tugmasini bosing.';

  @override
  String get blockEnterKeys =>
      'ElevenLabs va Gemini kalitlaringizni kiriting: ulanish yonidagi «O\'zgartirish» tugmasini bosing, so\'ng «Menda o\'z API kalitlarim bor» bo\'limini oching.';

  @override
  String get blockBalanceEmpty => 'Balansingiz bo\'sh. Boshlash uchun hisobni to\'ldiring.';

  @override
  String get warnBluetoothMicWindows =>
      'Bluetooth mikrofon: bunda Windows naushnikni Hands-Free rejimiga o\'tkazadi — stereo ovoz o\'chadi, qo\'ng\'iroq sifati telefon darajasiga tushadi. Noutbukning o\'z mikrofonini yoki USB mikrofonni tanlang, naushnikni faqat tinglash uchun qoldiring.';

  @override
  String warnHeadphonesNotSystemOutput(String headphones, String output) {
    return 'Tarjima \"$headphones\" qurilmasida yangraydi, tizim esa ovozni \"$output\" qurilmasiga chiqaradi. Mikrofon yonidagi karnaylar aks-sado beradi.';
  }

  @override
  String warnSpeakersBidirectional(String headphones) {
    return '\"$headphones\" — karnay: mikrofon suhbatdoshni ham, tarjimani ham eshitadi, shunda siz aytmagan gaplar ham tarjima bo\'lib ketishi mumkin. Naushnik taqing. Naushnik shu chiqishga ulangan bo\'lsa, buni e\'tiborsiz qoldiring.';
  }

  @override
  String noticeMicLost(String name) {
    return '\"$name\" mikrofoni endi mavjud emas. Boshqa mikrofon tanlang.';
  }

  @override
  String noticeHeadphonesLost(String name) {
    return '\"$name\" naushnigi endi mavjud emas. Boshqa naushnik tanlang.';
  }

  @override
  String get startSession => 'Sessiyani boshlash';

  @override
  String get stopSession => 'Sessiyani to\'xtatish';

  @override
  String get setupLocked => 'Sessiya davomida sozlamalar qulflangan.';

  @override
  String get sectionLanguageMode => 'Til va rejim';

  @override
  String get languageUz => 'O\'zbekcha';

  @override
  String get languageEn => 'Inglizcha';

  @override
  String get languageRu => 'Ruscha';

  @override
  String get languageTr => 'Turkcha';

  @override
  String get myLanguage => 'Mening tilim';

  @override
  String get theirLanguage => 'Suhbatdosh tili';

  @override
  String get modeCaptionsTitle => 'Faqat subtitr';

  @override
  String get modeCaptionsDesc => 'Ikki tomonga jonli subtitrlar. Ovoz chiqarilmaydi.';

  @override
  String get modeIncomingTitle => 'Kiruvchi ovoz';

  @override
  String get modeIncomingDesc =>
      'Ikki tomonga subtitrlar, shuningdek suhbatdoshingiz nutqi sizning tilingizga tarjima qilinib naushnikda eshitiladi.';

  @override
  String get modeBidirectionalTitle => 'Ikki tomonlama ovoz';

  @override
  String get modeBidirectionalDesc =>
      'Bundan tashqari tarjimangiz sintez qilingan ovozda virtual mikrofon orqali suhbatga yetkaziladi.';

  @override
  String get sectionDevices => 'Qurilmalar';

  @override
  String get deviceMicrophone => 'Mikrofon';

  @override
  String get deviceHeadphones => 'Naushnik';

  @override
  String virtualMicFound(String name) {
    return 'Virtual mikrofon: $name topildi';
  }

  @override
  String virtualMicFoundWindows(String name) {
    return 'Virtual mikrofon: $name topildi. Uchrashuv ilovasida mikrofon sifatida CABLE Output\'ni tanlang.';
  }

  @override
  String get blackHoleMissingNotice =>
      'BlackHole 2ch o\'rnatilmagan — chiquvchi ovoz mavjud emas, subtitrlar ishlayveradi';

  @override
  String blackHoleInstallWith(String command) {
    return 'O\'rnatish: $command';
  }

  @override
  String get vbCableMissingNotice => 'VB-CABLE o\'rnatilmagan — chiquvchi ovoz mavjud emas, subtitrlar ishlayveradi';

  @override
  String vbCableDownloadFrom(String url) {
    return 'Bepul yuklab olish: $url';
  }

  @override
  String get sectionMeetingSource => 'Uchrashuv manbai';

  @override
  String get noAudioApps =>
      'Hozir hech bir ilova ovoz ishlatmayapti. Uchrashuv ilovasini oching va «Yangilash» tugmasini bosing.';

  @override
  String processPid(int pid) {
    return 'pid $pid';
  }

  @override
  String get processPlaying => 'ovoz chiqarmoqda';

  @override
  String get sectionGateway => 'Chiquvchi gaplar va ulanish';

  @override
  String get outgoingTurnMode => 'Gapni yuborish usuli';

  @override
  String get turnPttTitle => 'Bosib turib gapirish';

  @override
  String get turnPttDesc => 'Gapirayotganda tugmani yoki Probel klavishini bosib turing.';

  @override
  String get turnVadTitle => 'Avtomatik: VAD';

  @override
  String get turnVadDesc => 'Pauza qilganingizda nutqingiz yuboriladi.';

  @override
  String get turnPredictionTitle => 'Avtomatik: gap tugashini aniqlash';

  @override
  String get turnPredictionDesc => 'Fikringizni tugatganingizni o\'zi aniqlaydi.';

  @override
  String get gatewayUrl => 'Gateway manzili';

  @override
  String get accessToken => 'Kirish tokeni';

  @override
  String get translationModelOptional => 'Tarjima modeli (ixtiyoriy)';

  @override
  String get keytermsLabel => 'Nomlar va atamalar (ixtiyoriy)';

  @override
  String get keytermsHint => 'Google Meet, Zoom, ismlar — vergul bilan ajrating';

  @override
  String get uzSttLabel => 'O\'zbekcha nutqni tanish';

  @override
  String get uzSttElevenLabsDesc => 'Gapirayotganingizda matn chiqadi.';

  @override
  String get uzSttGapiDesc =>
      'O\'zbekchani yaxshiroq tushunadi. «Bosib turib gapirish»da ishlaydi: matn tugmani qo\'yib yuborganingizda chiqadi.';

  @override
  String get testDevicesTitle => 'Qurilmalarni sinash';

  @override
  String get testDevicesUnavailable => 'Sessiya davomida mavjud emas';

  @override
  String get testDevicesSubtitle => 'Daraja o\'lchagichlar, sinov ovozi, ruxsat';

  @override
  String get levelMic => 'Mikrofon darajasi';

  @override
  String get levelSource => 'Uchrashuv manbai darajasi';

  @override
  String get levelSilent => 'jim';

  @override
  String get testHeadphones => 'Naushnikni sinash';

  @override
  String get testVirtualMic => 'Virtual mikrofonni sinash';

  @override
  String get testToneNote =>
      'Har bir sinov bitta sokin ovoz chiqaradi. Sinashdan oldin BlackHole 2ch ishlatayotgan qo\'ng\'iroqdan chiqing.';

  @override
  String get testToneNoteWindows =>
      'Har bir sinov bitta sokin ovoz chiqaradi. Sinashdan oldin CABLE Output ishlatayotgan qo\'ng\'iroqdan chiqing.';

  @override
  String micPermission(String status) {
    return 'Mikrofon ruxsati: $status';
  }

  @override
  String get permissionGranted => 'berilgan';

  @override
  String get permissionDenied => 'rad etilgan';

  @override
  String get permissionUndetermined => 'so\'ralmagan';

  @override
  String get permissionRequest => 'So\'rash';

  @override
  String get micPrivacyWindows =>
      'Windows\'da kompyuter ilovalarining mikrofonga kirishi tizim sozlamasi bilan boshqariladi. Mikrofon darajasi jim tursa, Settings → Privacy & security → Microphone bo\'limida «Let desktop apps access your microphone» sozlamasini yoqing.';

  @override
  String get routingTitle => 'Yo\'naltirish ko\'rsatmalari';

  @override
  String get routingSubtitle => 'Zoom, Meet va Upwork\'ni sozlash';

  @override
  String get routingZoomDesktopTitle => 'Zoom (kompyuter ilovasi)';

  @override
  String get routingZoom1 => 'Zoom\'ni oching → Settings → Audio.';

  @override
  String get routingZoom2 => 'Mikrofon: BlackHole 2ch.';

  @override
  String get routingZoom2Windows => 'Mikrofon: CABLE Output (VB-Audio Virtual Cable).';

  @override
  String get routingZoom3 => 'Karnay: naushnigingiz.';

  @override
  String get routingZoom4 => 'Gapirishdan oldin sessiyani shu yerda boshlang.';

  @override
  String get routingWebTitle => 'Zoom (brauzer) / Google Meet';

  @override
  String get routingWeb1 => 'Qo\'ng\'iroq uchun brauzerning audio sozlamalarini oching.';

  @override
  String get routingWeb2 => 'Mikrofon: BlackHole 2ch. Karnay: naushnigingiz.';

  @override
  String get routingWeb2Windows => 'Mikrofon: CABLE Output (VB-Audio Virtual Cable). Karnay: naushnigingiz.';

  @override
  String get routingWeb3 => 'Alohida brauzer oynasidan foydalaning va ovoz chiqaradigan boshqa yorliqlarni yoping.';

  @override
  String get routingUpworkTitle => 'Upwork';

  @override
  String get routingUpwork1 => 'Qo\'ng\'iroqni Upwork Messages bo\'limidan boshlang.';

  @override
  String get routingUpwork2 => 'Keyin yuqoridagi Zoom yoki brauzer sozlamalaridan foydalaning.';

  @override
  String get routingBackTitle => 'Odatiy holatga qaytish';

  @override
  String get routingBack1 => 'Uchrashuv ilovasida haqiqiy mikrofoningizni qayta tanlang.';

  @override
  String get routingBack2 => 'Sessiyani shu yerda to\'xtating.';

  @override
  String routingInstallVirtual(String command) {
    return 'Virtual mikrofonni o\'rnatish: $command';
  }

  @override
  String routingInstallVirtualWindows(String url) {
    return 'Virtual mikrofon VB-CABLE\'ni o\'rnatish (bepul): $url';
  }

  @override
  String get consentTitle => 'Avval boshqa ishtirokchilarga ayting';

  @override
  String get consentIntro => 'Boshlashdan oldin bu gapni ayting yoki qo\'ng\'iroq chatiga qo\'ying.';

  @override
  String get consentCopyEnglish => 'Inglizchasini nusxalash';

  @override
  String get consentCopyRussian => 'Ruschasini nusxalash';

  @override
  String get consentCheckbox => 'Boshqa ishtirokchilar xabardor qilindi va rozilik berdi';

  @override
  String get laneOut => 'Siz → suhbatdosh';

  @override
  String get laneIn => 'Suhbatdosh → siz';

  @override
  String get noCaptions => 'Hozircha subtitrlar yo\'q';

  @override
  String get turnInProgress => 'Hali davom etmoqda';

  @override
  String get turnSkippedSameLanguage => 'Tarjima qilinmadi — gap allaqachon tarjima tilida';

  @override
  String get turnSkippedEcho => 'E\'tiborga olinmadi — o\'z tarjima ovozimiz qaytib keldi (aks-sado)';

  @override
  String stateChip(String state) {
    return 'Holat: $state';
  }

  @override
  String get stateIdle => 'Kutmoqda';

  @override
  String get stateConnecting => 'Ulanmoqda';

  @override
  String get stateReady => 'Tayyor';

  @override
  String get stateActive => 'Faol';

  @override
  String get stateDegraded => 'Cheklangan holatda';

  @override
  String get stateStopping => 'To\'xtatilmoqda';

  @override
  String get outReady => 'Chiquvchi: tayyor';

  @override
  String get outNotReady => 'Chiquvchi: tayyor emas';

  @override
  String get inReady => 'Kiruvchi: tayyor';

  @override
  String get inNotReady => 'Kiruvchi: tayyor emas';

  @override
  String get capturing => 'Ovoz olinmoqda';

  @override
  String get latencyNone => 'Kechikish: —';

  @override
  String latencyValue(int ms) {
    return 'Kechikish: $ms ms';
  }

  @override
  String get latencyNoMeasurements => 'Hozircha o\'lchovlar yo\'q';

  @override
  String get latencyLastTurnOut => 'Oxirgi gap (siz → suhbatdosh)';

  @override
  String get latencyLastTurnIn => 'Oxirgi gap (suhbatdosh → siz)';

  @override
  String latencyStt(int ms) {
    return 'Nutqni aniqlash: $ms ms';
  }

  @override
  String latencyTranslateFirst(int ms) {
    return 'Tarjimaning birinchi matni: $ms ms';
  }

  @override
  String latencyTranslateTotal(int ms) {
    return 'Tarjima to\'liq: $ms ms';
  }

  @override
  String latencyTtsFirst(int ms) {
    return 'Ovozning birinchi chiqishi: $ms ms';
  }

  @override
  String latencyTtsTotal(int ms) {
    return 'Ovoz to\'liq: $ms ms';
  }

  @override
  String latencyAudioLength(int ms) {
    return 'Audio uzunligi: $ms ms';
  }

  @override
  String latencyModel(String model) {
    return 'Tarjima modeli: $model';
  }

  @override
  String get panicStop => 'Favqulodda to\'xtatish (Esc)';

  @override
  String get muteOutgoing => 'Chiquvchi nutqimni o\'chirish';

  @override
  String get muteIncoming => 'Kiruvchi ovozni o\'chirish';

  @override
  String get bypassLabel => 'Asl mikrofonni uzatish';

  @override
  String switchOn(String label) {
    return '$label: yoqilgan';
  }

  @override
  String switchOff(String label) {
    return '$label: o\'chirilgan';
  }

  @override
  String get bypassDialogTitle => 'Haqiqiy mikrofoningiz qo\'ng\'iroqqa uzatilsinmi?';

  @override
  String get bypassDialogBody =>
      'Bu rejimda ovozingiz tarjimasiz qo\'ng\'iroqqa boradi. Faqat to\'g\'ridan-to\'g\'ri gapirmoqchi bo\'lganda yoqing.';

  @override
  String get bypassTurnOn => 'Bypassni yoqish';

  @override
  String get pttSemantics => 'Bosib turib gapirish. Gapirayotganda bosib turing.';

  @override
  String get turnModeLabel => 'Chiquvchi nutq rejimi';

  @override
  String get turnModeHold => 'Bosib turib';

  @override
  String get turnModeAuto => 'Avtomatik';

  @override
  String get talkNoSession => 'Sessiya boshlanganda ishlaydi';

  @override
  String get talkConnecting => 'Ulanmoqda…';

  @override
  String get talkHoldReady => 'Bosib turing yoki Probel';

  @override
  String get talkHoldHeld => 'Gapiring… qo\'yib yuborsangiz yuboriladi';

  @override
  String get talkListening => 'Tinglayapman — pauzada o\'zi yuboradi';

  @override
  String get talkTranslationPlaying => 'Tarjima eshittirilmoqda — tugagach yana tinglayman';

  @override
  String get talkMuted => 'Mikrofon o\'chiq — hech narsa yuborilmaydi';

  @override
  String get talkBypass => 'Tarjimasiz — mikrofon to\'g\'ridan-to\'g\'ri qo\'ng\'iroqda';

  @override
  String get errModeSwitchUnsupported =>
      'Bu gateway sessiya davomida rejimni almashtira olmaydi. Boshqa rejim uchun sessiyani to\'xtatib, qayta boshlang.';

  @override
  String get errGapiUnsupported =>
      'Bu gateway Gapi\'ni ishlata olmaydi: bu sessiyada o\'zbekcha nutqni ElevenLabs taniydi.';

  @override
  String get errGapiUnavailable =>
      'Gapi javob bermayapti: sessiya oxirigacha o\'zbekcha nutqni ElevenLabs taniydi. Oxirgi gap yo\'qolgan bo\'lishi mumkin.';

  @override
  String get showOriginal => 'Asl matnni ko\'rsatish';

  @override
  String get showTranslated => 'Tarjimani ko\'rsatish';

  @override
  String get captionsSmaller => 'Subtitrlarni kichraytirish';

  @override
  String get captionsLarger => 'Subtitrlarni kattalashtirish';

  @override
  String captionSize(int size) {
    return 'O\'lcham $size';
  }

  @override
  String get rateGood => 'Yaxshi tarjima';

  @override
  String get rateBad => 'Yomon tarjima';

  @override
  String get exportConversation => 'Suhbatni eksport qilish';

  @override
  String get exportConsentTitle => 'Suhbat eksport qilinsinmi?';

  @override
  String get exportConsentBody =>
      'Faylda sizning so\'zlaringiz bilan birga suhbatdoshingiz so\'zlari ham bo\'ladi. U bunga rozilik berganini tasdiqlang.';

  @override
  String get exportConsentConfirm => 'U rozi bo\'ldi — eksport qilish';

  @override
  String exportSaved(String path) {
    return 'Saqlandi: $path';
  }

  @override
  String get exportDocTitle => 'LiveBridge AI suhbati';

  @override
  String exportDocExported(String time) {
    return 'Eksport vaqti: $time';
  }

  @override
  String exportDocLanguages(String pair) {
    return 'Tillar: $pair';
  }

  @override
  String exportDocMode(String mode) {
    return 'Rejim: $mode';
  }

  @override
  String get exportDocNoTurns => 'Hali tugallangan gaplar yo\'q.';

  @override
  String get exportDocOriginal => 'Asl matn';

  @override
  String get exportDocTranslation => 'Tarjima';

  @override
  String get exportDocRating => 'Sizning bahoingiz';

  @override
  String get exportDocRatingGood => 'yaxshi';

  @override
  String get exportDocRatingBad => 'yomon';

  @override
  String get analyticsTitle => 'Analitika';

  @override
  String get analyticsSubtitle => 'Sessiyalaringiz haqida raqamlar — hech qachon matn emas';

  @override
  String get analyticsPrivacy =>
      'Jurnalda faqat raqamlar bor: vaqtlar, sonlar, xato kodlari va baholaringiz. Unda suhbat matni yo\'q va u shu Mac\'dan chiqmaydi.';

  @override
  String get analyticsPrivacyWindows =>
      'Jurnalda faqat raqamlar bor: vaqtlar, sonlar, xato kodlari va baholaringiz. Unda suhbat matni yo\'q va u shu kompyuterdan chiqmaydi.';

  @override
  String get analyticsEnabled => 'Analitikani shu Mac\'da yozib borish';

  @override
  String get analyticsEnabledWindows => 'Analitikani shu kompyuterda yozib borish';

  @override
  String analyticsSessions(int count) {
    return 'Sessiyalar: $count';
  }

  @override
  String analyticsTurns(int count) {
    return 'Tarjima qilingan gaplar: $count';
  }

  @override
  String analyticsFirst(String time) {
    return 'Birinchi yozuv: $time';
  }

  @override
  String analyticsLast(String time) {
    return 'Oxirgi yozuv: $time';
  }

  @override
  String get analyticsTimingTitle => 'Vaqtlar (ms)';

  @override
  String get analyticsColCount => 'Soni';

  @override
  String get analyticsColP50 => 'p50';

  @override
  String get analyticsColP95 => 'p95';

  @override
  String get analyticsColMax => 'Maks.';

  @override
  String get analyticsRowE2e => 'Boshidan oxirigacha';

  @override
  String get analyticsRowStt => 'Nutqni aniqlash';

  @override
  String get analyticsRowTranslateFirst => 'Tarjima, birinchi matn';

  @override
  String get analyticsRowTranslateTotal => 'Tarjima, to\'liq';

  @override
  String get analyticsRowTtsFirst => 'Ovoz, birinchi chiqish';

  @override
  String get analyticsErrorsTitle => 'Xatolar (kod bo\'yicha)';

  @override
  String get analyticsNoErrors => 'Xatolar qayd etilmagan';

  @override
  String analyticsReconnects(int count) {
    return 'Qayta ulanishlar: $count';
  }

  @override
  String analyticsEmptyTurns(int count) {
    return 'Bo\'sh gaplar: $count';
  }

  @override
  String analyticsRatedGood(int count) {
    return '\"Yaxshi\" deb baholangan: $count';
  }

  @override
  String analyticsRatedBad(int count) {
    return '\"Yomon\" deb baholangan: $count';
  }

  @override
  String analyticsFileSize(String sizeText) {
    return 'Jurnal hajmi: $sizeText';
  }

  @override
  String analyticsPath(String path) {
    return 'Fayl: $path';
  }

  @override
  String get analyticsExportLog => 'Jurnalni eksport qilish';

  @override
  String get analyticsClearLog => 'Jurnalni tozalash';

  @override
  String get analyticsClearTitle => 'Analitika jurnali tozalansinmi?';

  @override
  String get analyticsClearBody => 'Bu Mac\'dagi barcha yozilgan raqamlar o\'chiriladi. Buni qaytarib bo\'lmaydi.';

  @override
  String get analyticsClearBodyWindows =>
      'Bu kompyuterdagi barcha yozilgan raqamlar o\'chiriladi. Buni qaytarib bo\'lmaydi.';

  @override
  String get copy => 'Nusxalash';

  @override
  String get telemetryTitle => 'Dasturchiga anonim statistikani yuborish';

  @override
  String get telemetryNeedsAnalytics => 'Avval yuqoridagi analitika yozuvini yoqing — yuborish shu jurnalni yuklaydi.';

  @override
  String get telemetryDialogTitle => 'Anonim statistika yuborilsinmi?';

  @override
  String get telemetryDialogSent =>
      'Yuboriladi: vaqtlar, sonlar, xato kodlari, matn uzunligi (belgilarda), yoqdi/yoqmadi baholaringiz, ilova versiyasi, macOS versiyasi, interfeys tili va tasodifiy o\'rnatish ID\'si.';

  @override
  String get telemetryDialogSentWindows =>
      'Yuboriladi: vaqtlar, sonlar, xato kodlari, matn uzunligi (belgilarda), yoqdi/yoqmadi baholaringiz, ilova versiyasi, Windows versiyasi, interfeys tili va tasodifiy o\'rnatish ID\'si.';

  @override
  String get telemetryDialogNever =>
      'Hech qachon yuborilmaydi: aytilgan gaplar, tarjimalar, audio, qurilma nomlari, gateway manzili va kalitlar.';

  @override
  String get telemetryDialogWhere => 'Qayerga boradi: dasturchining saytiga — jaysonkhan.com.';

  @override
  String get telemetryDialogOff => 'Buni istalgan vaqtda o\'chirib qo\'yishingiz mumkin.';

  @override
  String telemetryPending(int count) {
    return 'Yuklanishni kutayotgan yozuvlar: $count';
  }

  @override
  String telemetryLastUpload(String time) {
    return 'Oxirgi yuklash: $time';
  }

  @override
  String get telemetryNever => 'hech qachon';

  @override
  String telemetryLastError(String error) {
    return 'Oxirgi yuklash xatosi: $error';
  }

  @override
  String get telemetryInstallId => 'O\'rnatish ID\'si';

  @override
  String get telemetryStatsPage => 'Ochiq statistika sahifasi';

  @override
  String get feedbackButton => 'Fikr yuborish';

  @override
  String get feedbackNote => 'Xabaringiz dasturchiga boradi. E-pochtangiz faqat sizga javob berish uchun ishlatiladi.';

  @override
  String get feedbackMessageLabel => 'Xabaringiz';

  @override
  String get feedbackEmailLabel => 'E-pochta (ixtiyoriy)';

  @override
  String get feedbackEmailInvalid => 'To\'g\'ri e-pochta manzilini kiriting yoki bo\'sh qoldiring.';

  @override
  String get feedbackRatingLabel => 'Baho (ixtiyoriy)';

  @override
  String feedbackStar(int count) {
    return '5 yulduzdan $count';
  }

  @override
  String get feedbackSend => 'Yuborish';

  @override
  String get feedbackSent => 'Rahmat — fikringiz yuborildi.';

  @override
  String get feedbackRateLimited => 'So\'nggi vaqtda juda ko\'p xabar yuborildi. Keyinroq qayta urinib ko\'ring.';

  @override
  String get feedbackFailed => 'Fikringizni yuborib bo\'lmadi. Ulanishni tekshirib, qayta urinib ko\'ring.';

  @override
  String get sectionVoices => 'Ovozlar';

  @override
  String get voiceOut => 'Mening ovozim (chiquvchi)';

  @override
  String get voiceIn => 'Suhbatdosh ovozi (kiruvchi)';

  @override
  String get voiceDefault => 'Standart';

  @override
  String get voiceChange => 'O\'zgartirish';

  @override
  String get voiceNeedsToken =>
      'Ovoz tanlash uchun gateway tokenini kiriting: ulanish yonidagi «O\'zgartirish» tugmasini bosing.';

  @override
  String get voicePickerTitleOut => 'Mening ovozim';

  @override
  String get voicePickerTitleIn => 'Suhbatdosh ovozi';

  @override
  String get voiceSearch => 'Ovozlarni qidirish';

  @override
  String get voiceFilterAll => 'Hammasi';

  @override
  String get voiceFilterGender => 'Jins';

  @override
  String get voiceFilterAge => 'Yosh';

  @override
  String get voiceFilterAccent => 'Aksent';

  @override
  String get voiceFilterLanguage => 'Til';

  @override
  String get voiceFilterUseCase => 'Qo\'llanish';

  @override
  String get voiceGenderMale => 'Erkak';

  @override
  String get voiceGenderFemale => 'Ayol';

  @override
  String get voiceGenderNeutral => 'Neytral';

  @override
  String get voiceAgeYoung => 'Yosh';

  @override
  String get voiceAgeMiddle => 'O\'rta yosh';

  @override
  String get voiceAgeOld => 'Keksa';

  @override
  String get voicePlaySample => 'Namunani eshitish';

  @override
  String get voiceStopSample => 'To\'xtatish';

  @override
  String get voiceNoSample => 'Namuna yo\'q';

  @override
  String get voiceNoMatch => 'Mos ovoz topilmadi';

  @override
  String get voiceRetry => 'Qayta urinish';

  @override
  String get voicesUnauthorized => 'Gateway tokenni qabul qilmadi.';

  @override
  String get voicesUnsupported => 'Bu gateway ovozlar ro\'yxatini bera olmaydi. Ovoz tanlash uchun uni yangilang.';

  @override
  String get voicesUnavailable => 'Ovozlar ro\'yxati hozir mavjud emas.';

  @override
  String get voicesNetwork => 'Gateway\'ga ulanib bo\'lmadi.';

  @override
  String get voicesInvalidKey => 'ElevenLabs kalitingizni qabul qilmadi. To\'g\'riligini tekshiring.';

  @override
  String get errVoiceNotFound => 'Tanlangan ovoz mavjud emas. Boshqasini tanlang yoki Standart ovozga qayting.';

  @override
  String get onboardingTitle => 'Real vaqtdagi tarjimon';

  @override
  String get onboardingSubtitle => 'Kiring va 5 daqiqani bepul sinab ko\'ring';

  @override
  String get signInWithGoogle => 'Google bilan kirish';

  @override
  String get onboardingOwnKeys => 'Menda o\'z API kalitlarim bor';

  @override
  String get elevenlabsKey => 'ElevenLabs API kaliti';

  @override
  String get geminiKey => 'Gemini API kaliti';

  @override
  String get saveAndContinue => 'Saqlash va davom etish';

  @override
  String get showSecret => 'Ko\'rsatish';

  @override
  String get hideSecret => 'Yashirish';

  @override
  String get onboardingOwnGateway => 'O\'z gateway\'im';

  @override
  String get onboardingSaveFailed => 'Saqlab bo\'lmadi. Qayta urinib ko\'ring.';

  @override
  String get onboardingBack => 'Orqaga';

  @override
  String get signInWaitingTitle => 'Brauzerda davom eting';

  @override
  String get signInWaitingHint => 'Sahifadagi kod shu kod ekanini tekshiring va tasdiqlang.';

  @override
  String get signInOpenAgain => 'Qayta ochish';

  @override
  String get signInOpenManually => 'Ushbu manzilni brauzerda oching:';

  @override
  String get signInExpired => 'Kod muddati tugadi. Qaytadan kiring.';

  @override
  String get signInDenied => 'Brauzerda kirish rad etildi.';

  @override
  String get signInNetwork => 'Kirish xizmatiga ulanib bo\'lmadi. Internet aloqasini tekshiring.';

  @override
  String get signInRateLimited => 'Urinishlar juda ko\'p. Bir daqiqa kutib, qayta urinib ko\'ring.';

  @override
  String get noticeSignedOut => 'Hisobingizdan chiqarildingiz. Qaytadan kiring.';

  @override
  String get topUp => 'Hisobni to\'ldirish';

  @override
  String get accountPage => 'Hisob sahifasi';

  @override
  String get signOut => 'Chiqish';

  @override
  String get changeConnection => 'Ulanishni o\'zgartirish';

  @override
  String get connectionOwnKeys => 'O\'z kalitlarim';

  @override
  String get connectionChange => 'O\'zgartirish';

  @override
  String chipMinutes(int minutes) {
    return '≈ $minutes daq';
  }

  @override
  String get topUpTitle => 'Hisobni to\'ldiring';

  @override
  String topUpMinutes(int minutes) {
    return '$minutes daqiqa';
  }

  @override
  String get topUpTaxNote => 'Narxlar soliqsiz; to\'lov sahifasida jami summa ko\'rsatiladi.';

  @override
  String get topUpNoPackages => 'Paketlarni yuklab bo\'lmadi.';

  @override
  String get topUpTryAgain => 'Qayta urinish';

  @override
  String get topUpRateLimited => 'Urinishlar juda ko\'p. Bir daqiqa kutib, qayta urinib ko\'ring.';

  @override
  String get topUpNetwork => 'Saytga ulanib bo\'lmadi. Internet aloqasini tekshiring.';

  @override
  String get topUpUnavailable => 'To\'lov sahifasini hozir ochib bo\'lmadi. Keyinroq urinib ko\'ring.';

  @override
  String get bannerBalanceEmpty => 'Balans tugadi — hisobni to\'ldiring';

  @override
  String get bannerBillingUnavailable => 'To\'lov xizmatiga ulanib bo\'lmadi. Qayta urinib ko\'ring.';

  @override
  String get bannerIdleTimeout => 'Seans 10 daqiqa gapirilmagani uchun tugadi.';

  @override
  String get bannerSessionReplaced => 'Seans boshqa qurilmada davom ettirildi.';

  @override
  String get bannerSessionLimit => 'Xizmat band. Bir daqiqadan so\'ng qayta urinib ko\'ring.';

  @override
  String get connectionAccount => 'Hisobingiz';

  @override
  String get close => 'Yopish';

  @override
  String get reportButton => 'Muammo haqida xabar berish';

  @override
  String get reportNote =>
      'Nima noto\'g\'ri ishlaganini yozing. Xabar dasturchiga boradi; e-pochta faqat sizga javob berish uchun ishlatiladi.';

  @override
  String get reportMessageLabel => 'Nima bo\'ldi?';

  @override
  String get reportIncludeLog => 'Diagnostika jurnalini qo\'shish';

  @override
  String get reportIncludeLogNote =>
      'Ilova ishga tushgandan beri sozlamalar, qurilmalar, xatolar va vaqtlar. Aytilgan gaplar, kalitlar va tokenlar hech qachon kirmaydi.';

  @override
  String get reportShowLog => 'Nima yuborilishini ko\'rish';

  @override
  String get reportPreviewTitle => 'Nima yuboriladi';

  @override
  String get reportSent => 'Xabar yuborildi. Rahmat!';

  @override
  String get reportFailed => 'Xabar yuborilmadi. Internetni tekshirib, qayta urinib ko\'ring.';

  @override
  String get reportRejected =>
      'Sayt xabarni qabul qilmadi. E-pochta manzilini tekshiring yoki «Diagnostika jurnalini qo\'shish» belgisini olib tashlab, qayta yuboring.';

  @override
  String get setupChecklistTitle => 'Qo\'ng\'iroqqa tayyorgarlik';

  @override
  String setupStepsReady(int ready, int total) {
    return '$total tadan $ready tasi tayyor';
  }

  @override
  String get stepMeetingAppTitle => 'Uchrashuv ilovasi';

  @override
  String get stepConnectionTitle => 'Ulanish va gapirish';

  @override
  String get stepStatusReady => 'Tayyor';

  @override
  String get stepStatusWarning => 'Tayyor, izohni ko\'ring';

  @override
  String get stepStatusTodo => 'E\'tiboringiz kerak';

  @override
  String get meetingAppNone => 'Hech qaysi — faqat mening gapim tarjima qilinadi';

  @override
  String get meetingAppHowTo => 'Zoom yoki Google Meet sozlamasida tanlang:';

  @override
  String meetingAppMic(String name) {
    return 'Mikrofon: $name';
  }

  @override
  String meetingAppSpeaker(String name) {
    return 'Dinamik: $name';
  }

  @override
  String get meetingAppNotCableSpeaker =>
      'Dinamik sifatida hech qachon CABLE Input\'ni tanlamang: qo\'ng\'iroqni eshitmay qolasiz.';

  @override
  String get wearingHeadphonesQuestion => 'Naushnik taqqanmisiz?';

  @override
  String get answerYes => 'Ha';

  @override
  String get answerNo => 'Yo\'q';

  @override
  String get warnNoHeadphones =>
      'Naushniksiz qo\'ng\'iroq ovozi mikrofoningizga tushadi va suhbatdoshning gaplari sizning tarjimangizga aralashib ketishi mumkin. Naushnik taqing yoki «Bosib turib gapirish»dan foydalaning.';

  @override
  String get warnNoMeetingApp =>
      'Uchrashuv ilovasi tanlanmagan: suhbatdoshning gapi subtitr ham, tarjima ham qilinmaydi.';

  @override
  String get moreSettingsTitle => 'Qo\'shimcha sozlamalar';

  @override
  String get moreSettingsSubtitle => 'Tarjima modeli';

  @override
  String errorCode(String code) {
    return 'Kod: $code';
  }
}
