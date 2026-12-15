// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appName => 'TimestampCamera';

  @override
  String get noLocation => 'Không có vị trí';

  @override
  String get cameraPermissionNeeded =>
      'Cần quyền camera để chụp ảnh. Vui lòng cấp quyền trong Cài đặt.';

  @override
  String get openSettings => 'Mở Cài đặt';

  @override
  String get retry => 'Thử lại';

  @override
  String get flash => 'Đèn flash';

  @override
  String get grid => 'Lưới';

  @override
  String get steady => 'Máy vững';

  @override
  String get holdSteady => 'Giữ vững máy';

  @override
  String get lockFocus => 'Khóa nét và phơi sáng';

  @override
  String get settings => 'Cài đặt';

  @override
  String get gallery => 'Thư viện';

  @override
  String get shutter => 'Chụp ảnh';

  @override
  String get flipCamera => 'Đổi camera';

  @override
  String get errPermission =>
      'Bị từ chối quyền. Vui lòng cấp quyền trong Cài đặt.';

  @override
  String get errCameraBusy =>
      'Camera đang được ứng dụng khác sử dụng. Hãy đóng nó rồi thử lại.';

  @override
  String get errOutOfMemory =>
      'Không đủ bộ nhớ. Hãy giải phóng dung lượng rồi thử lại.';

  @override
  String get errCapture => 'Không chụp được ảnh. Vui lòng thử lại.';

  @override
  String get errWatermark => 'Không thể thêm watermark vào ảnh.';

  @override
  String get errSave => 'Không thể lưu ảnh.';

  @override
  String get errRecordTooShort => 'Video quá ngắn nên không thể lưu.';

  @override
  String get modePhoto => 'Ảnh';

  @override
  String get modeVideo => 'Video';

  @override
  String get processingVideo => 'Đang chèn watermark vào video…';

  @override
  String get recordingLabel => 'REC';

  @override
  String get videoLabel => 'Video';

  @override
  String get errNotFound => 'Không tìm thấy ảnh.';

  @override
  String get errUnknown => 'Đã xảy ra lỗi. Vui lòng thử lại.';

  @override
  String get savedToGallery => 'Đã lưu vào album TimestampCamera';

  @override
  String get deletePhotoTitle => 'Xóa ảnh này?';

  @override
  String deletePhotosTitle(int count) {
    return 'Xóa $count ảnh?';
  }

  @override
  String get deletePhotoBody =>
      'Ảnh sẽ bị xóa khỏi ứng dụng. Bản đã lưu trong thư viện máy không bị ảnh hưởng.';

  @override
  String get cancel => 'Hủy';

  @override
  String get delete => 'Xóa';

  @override
  String get photo => 'Ảnh';

  @override
  String get blurWarning => 'Ảnh có thể bị mờ, chụp lại?';

  @override
  String get retake => 'Chụp lại';

  @override
  String get lowLightWarning =>
      'Ánh sáng yếu. Hãy bật đèn flash hoặc giữ máy vững hơn.';

  @override
  String get mockLocation => 'Vị trí có thể là giả lập';

  @override
  String get saved => 'Đã lưu';

  @override
  String get save => 'Lưu';

  @override
  String get share => 'Chia sẻ';

  @override
  String selectedCount(int count) {
    return 'Đã chọn $count';
  }

  @override
  String get filterByDate => 'Lọc theo ngày';

  @override
  String get noPhotos => 'Chưa có ảnh nào';

  @override
  String get sectionPhoto => 'Ảnh';

  @override
  String get photoQuality => 'Chất lượng';

  @override
  String get qualityMax => 'Tối đa';

  @override
  String get qualityBalanced => 'Cân bằng';

  @override
  String get photoFormat => 'Định dạng';

  @override
  String get formatHint => 'HEIC chỉ dùng trên iOS; Android lưu JPEG.';

  @override
  String get extensions => 'Chế độ HDR / Ban đêm';

  @override
  String get extensionsHint => 'Dùng xử lý HDR hoặc ban đêm của máy khi có.';

  @override
  String get sectionAntiBlur => 'Chống mờ';

  @override
  String get burst => 'Chụp liên tiếp 3 ảnh (chọn ảnh nét nhất)';

  @override
  String get burstHint => 'Chụp 3 khung hình và giữ lại khung nét nhất.';

  @override
  String get burstOff => 'Tắt';

  @override
  String get burstAuto => 'Khi thiếu sáng';

  @override
  String get burstOn => 'Luôn bật';

  @override
  String get captureWhenSteady => 'Chụp khi máy ổn định';

  @override
  String get captureWhenSteadyHint =>
      'Chờ tối đa 1 giây cho đến khi máy hết rung.';

  @override
  String get sectionWatermark => 'Watermark';

  @override
  String get watermarkEnabled => 'Thêm watermark';

  @override
  String get editWatermark => 'Chỉnh watermark';

  @override
  String get saveOriginal => 'Lưu thêm ảnh gốc';

  @override
  String get saveOriginalHint =>
      'Giữ một bản không có watermark trong ứng dụng.';

  @override
  String get sectionApp => 'Ứng dụng';

  @override
  String get language => 'Ngôn ngữ';

  @override
  String get systemDefault => 'Theo hệ thống';

  @override
  String get theme => 'Giao diện';

  @override
  String get themeLight => 'Sáng';

  @override
  String get themeDark => 'Tối';

  @override
  String get about => 'Giới thiệu và quyền riêng tư';

  @override
  String get aboutTagline =>
      'Ảnh chất lượng cao, đóng dấu thời gian, địa điểm và ghi chú.';

  @override
  String get privacyTitle => 'Quyền riêng tư';

  @override
  String get privacyBody =>
      'Mọi ảnh, vị trí và cài đặt chỉ lưu trên máy của bạn. Ứng dụng không có quảng cáo, không phân tích, không cần tài khoản. Yêu cầu mạng duy nhất là tra địa chỉ từ tọa độ (tùy chọn).';

  @override
  String get permCameraWhy => 'Camera: để chụp ảnh.';

  @override
  String get permLocationWhy =>
      'Vị trí: để đóng dấu tọa độ và địa chỉ lên ảnh. Không bắt buộc.';

  @override
  String get permPhotosWhy => 'Thư viện ảnh: để lưu ảnh vào máy.';

  @override
  String get onb1Title => 'Chất lượng ảnh cao nhất';

  @override
  String get onb1Body =>
      'Ảnh được chụp ở độ phân giải đầy đủ của cảm biến camera.';

  @override
  String get onb2Title => 'Thời gian, địa điểm, ghi chú';

  @override
  String get onb2Body =>
      'Đóng dấu ngày giờ, GPS, địa chỉ và ghi chú của bạn trực tiếp lên ảnh.';

  @override
  String get onb3Title => 'Hoạt động ngoại tuyến';

  @override
  String get onb3Body =>
      'Mọi thứ lưu trên máy. Không tài khoản, không theo dõi.';

  @override
  String get onb4Title => 'Quyền truy cập';

  @override
  String get next => 'Tiếp';

  @override
  String get grantAndStart => 'Cho phép và bắt đầu';

  @override
  String get fieldDateTime => 'Ngày giờ';

  @override
  String get fieldTimezone => 'Múi giờ';

  @override
  String get fieldCoordinates => 'Tọa độ';

  @override
  String get fieldAddress => 'Địa chỉ';

  @override
  String get fieldAltitude => 'Độ cao';

  @override
  String get fieldCompass => 'La bàn';

  @override
  String get fieldNote => 'Ghi chú';

  @override
  String get fieldProject => 'Tên dự án';

  @override
  String get fieldAuthor => 'Tên người chụp';

  @override
  String get tplMinimal => 'Tối giản';

  @override
  String get tplFull => 'Đầy đủ';

  @override
  String get tplDelivery => 'Giao hàng';

  @override
  String get tplConstruction => 'Công trường';

  @override
  String get tplAttendance => 'Chấm công';

  @override
  String get templates => 'Mẫu dựng sẵn';

  @override
  String get fieldsOrder => 'Trường hiển thị và thứ tự';

  @override
  String get texts => 'Văn bản';

  @override
  String get dateFormat => 'Định dạng ngày giờ';

  @override
  String get timezone => 'Múi giờ';

  @override
  String get size => 'Kích thước';

  @override
  String get opacity => 'Độ mờ';

  @override
  String get bold => 'In đậm';

  @override
  String get position => 'Vị trí';

  @override
  String get alignment => 'Căn lề';

  @override
  String get textColor => 'Màu chữ';

  @override
  String get backgroundColor => 'Màu nền';

  @override
  String get posTopLeft => 'Trên trái';

  @override
  String get posTopRight => 'Trên phải';

  @override
  String get posBottomLeft => 'Dưới trái';

  @override
  String get posBottomRight => 'Dưới phải';

  @override
  String get posBottomCenter => 'Giữa dưới';

  @override
  String get logo => 'Logo';

  @override
  String get sectionFileNaming => 'Đặt tên file';

  @override
  String get filePrefix => 'Tiền tố tên file';

  @override
  String get nameModeDateTime => 'Ngày + giờ';

  @override
  String get nameModeCounter => 'Số thứ tự';

  @override
  String exampleName(String name) {
    return 'Ví dụ: $name';
  }

  @override
  String get resetCounter => 'Đặt lại bộ đếm ảnh';

  @override
  String get rename => 'Đổi tên';

  @override
  String get renameTitle => 'Đổi tên ảnh';

  @override
  String get fileNameLabel => 'Tên file';

  @override
  String get renamed => 'Đã đổi tên';

  @override
  String get renameFailed => 'Không đổi tên được';

  @override
  String get aspectRatio => 'Tỷ lệ khung hình';

  @override
  String get timer => 'Hẹn giờ';

  @override
  String get off => 'Tắt';

  @override
  String get quickOptions => 'Tùy chọn nhanh';

  @override
  String get intervalShooting => 'Chụp định kỳ';

  @override
  String intervalRunning(int count) {
    return 'Đã chụp $count ảnh';
  }

  @override
  String get touchToShoot => 'Chạm màn hình để chụp';

  @override
  String get shutterSound => 'Âm thanh màn trập';

  @override
  String get gpsSearching => 'Đang tìm GPS...';

  @override
  String get gpsOk => 'GPS sẵn sàng';

  @override
  String get font => 'Phông chữ';

  @override
  String get fontSans => 'Không chân';

  @override
  String get fontSerif => 'Có chân';

  @override
  String get fontMono => 'Đơn cách';

  @override
  String get fontCondensed => 'Chữ hẹp';

  @override
  String get fontRounded => 'Bo tròn';

  @override
  String get fontHandwriting => 'Viết tay';

  @override
  String get margin => 'Lề';

  @override
  String get fieldSpeed => 'Tốc độ';

  @override
  String get fieldIndex => 'Số thứ tự ảnh';

  @override
  String get chooseLogo => 'Chọn logo';

  @override
  String get removeLogo => 'Xóa logo';

  @override
  String get inventoryReportTitle => 'Báo cáo kiểm kê thiết bị';

  @override
  String devicesCount(int count) {
    return 'Tổng số thiết bị: $count';
  }

  @override
  String get noPhotoFile => 'Không còn ảnh';

  @override
  String get exportInventoryPdf => 'Xuất PDF';

  @override
  String get minimap => 'Mini-map';

  @override
  String get minimapShow => 'In bản đồ nhỏ vào ảnh';

  @override
  String get minimapHint =>
      'Cần bật vị trí. Không có bản đồ tải sẵn thì in ô định vị đơn giản kèm ghim và hướng bắc.';

  @override
  String get minimapOnline => 'Tải bản đồ OpenStreetMap';

  @override
  String get minimapOnlineHint =>
      'Tải trước bản đồ khi đang xem trước (kèm tọa độ gửi tới OpenStreetMap). Tắt: hoàn toàn offline.';

  @override
  String get deviceLogs => 'File Excel thiết bị';

  @override
  String get noDeviceLogs =>
      'Chưa có file nào. Quét thông tin thiết bị rồi thêm vào Excel.';

  @override
  String rowsCount(int count) {
    return '$count dòng';
  }

  @override
  String deleteLogTitle(String name) {
    return 'Xóa $name?';
  }

  @override
  String get deleteLogBody =>
      'Toàn bộ các dòng đã ghi sẽ bị xóa. Ảnh không bị ảnh hưởng.';

  @override
  String get scanAfterCapture => 'Quét thông tin sau khi chụp';

  @override
  String get skipScan => 'Bỏ qua';

  @override
  String get addAndNext => 'Thêm và chụp tiếp';

  @override
  String get scanInfo => 'Quét thông tin thiết bị';

  @override
  String get scanInfoShort => 'Quét thiết bị';

  @override
  String get scanning => 'Đang đọc chữ trên ảnh...';

  @override
  String get serialNumber => 'Số serial (SN)';

  @override
  String get macAddress => 'Địa chỉ MAC';

  @override
  String get deviceModel => 'Model';

  @override
  String get noteLabel => 'Ghi chú';

  @override
  String get addToExcel => 'Thêm vào Excel';

  @override
  String get shareExcel => 'Chia sẻ file Excel';

  @override
  String get rescan => 'Quét lại';

  @override
  String get rawText => 'Văn bản nhận dạng được';

  @override
  String get scanNothing =>
      'Không đọc được SN, MAC hay model. Bạn có thể nhập tay.';

  @override
  String get aiVerify => 'Xác nhận bằng AI (Gemini)';

  @override
  String get aiKeyTitle => 'API key Gemini';

  @override
  String get aiKeyHint => 'Dán key lấy từ Google AI Studio';

  @override
  String get aiKeyPrivacy =>
      'Khi đã lưu key, mỗi lần quét trước hết chỉ chữ nhận dạng được gửi lên Google; nếu chưa rõ mới gửi thêm ảnh nhãn (đã thu nhỏ). Xóa key để tắt. Key chỉ lưu trên máy này.';

  @override
  String get aiErrKey => 'Chưa có API key hoặc key bị từ chối.';

  @override
  String get aiErrQuota => 'Đã hết hạn mức Gemini. Thử lại sau.';

  @override
  String get aiErrNetwork => 'Không kết nối được Gemini (mất mạng?).';

  @override
  String get aiErrParse => 'Gemini trả về kết quả không đọc được.';

  @override
  String get aiDone => 'Đã điền từ AI. Hãy đối chiếu lại với nhãn.';

  @override
  String get aiOffline =>
      'Đang offline: lưu theo kết quả đọc trên máy. AI sẽ tự đối chiếu lại khi có mạng.';

  @override
  String get aiPendingChip => 'Chờ AI đối chiếu';

  @override
  String addedToExcel(int count) {
    return 'Đã thêm vào Excel ($count dòng)';
  }

  @override
  String get duplicateSerial => 'Lưu ý: SN này đã có trong danh sách.';

  @override
  String excelFileHint(String name, int count) {
    return 'File: $name ($count dòng)';
  }

  @override
  String get colIndex => 'STT';

  @override
  String get colTime => 'Thời gian';

  @override
  String get colLatitude => 'Vĩ độ';

  @override
  String get colLongitude => 'Kinh độ';

  @override
  String get colAddress => 'Địa chỉ';

  @override
  String get colPhoto => 'Tên ảnh';

  @override
  String get loggedRows => 'Các dòng đã ghi';

  @override
  String get profiles => 'Hồ sơ (công trình, giao hàng...)';

  @override
  String get newProfile => 'Lưu thành hồ sơ mới';

  @override
  String get profileName => 'Tên hồ sơ';

  @override
  String get profileHint =>
      'Chạm để chuyển, giữ để đổi tên hoặc xóa. Thay đổi watermark sẽ tự lưu vào hồ sơ đang chọn.';

  @override
  String get quickNotes => 'Ghi chú nhanh';

  @override
  String get addQuickNote => 'Thêm vào ghi chú nhanh';

  @override
  String get quickNotesHint =>
      'Chạm để điền, giữ để xóa. Dùng biểu tượng micro trên bàn phím để nhập bằng giọng nói.';

  @override
  String get logoWithText => 'Cùng khối chữ';

  @override
  String get logoTopLeft => 'Góc trên trái';

  @override
  String get logoTopRight => 'Góc trên phải';

  @override
  String get logoBottomLeft => 'Góc dưới trái';

  @override
  String get logoBottomRight => 'Góc dưới phải';

  @override
  String get logoCenter => 'Giữa ảnh (mờ chìm)';

  @override
  String get logoTiled => 'Lặp chéo (chống chép)';

  @override
  String get logoSize => 'Kích thước logo';

  @override
  String get logoOpacity => 'Độ mờ logo';

  @override
  String get sizeLabel => 'Kích thước';

  @override
  String get ntpTitle => 'Giờ mạng (NTP)';

  @override
  String get ntpHint =>
      'Chỉnh giờ đóng dấu theo máy chủ thời gian trên mạng. Chỉ cần mạng lúc đồng bộ, chụp vẫn hoạt động offline.';

  @override
  String get sha256Label => 'SHA-256 của ảnh gốc';

  @override
  String get hashCopied => 'Đã sao chép mã băm';

  @override
  String get exportPdf => 'Xuất báo cáo PDF';

  @override
  String get pdfReportTitle => 'Báo cáo hình ảnh';

  @override
  String get pdfGenerating => 'Đang tạo PDF…';

  @override
  String get pdfFailed => 'Không tạo được PDF';

  @override
  String get pdfNoPhotos => 'Hãy chọn ít nhất một ảnh (video sẽ bị bỏ qua)';

  @override
  String pdfPageOf(int page, int total) {
    return 'Trang $page/$total';
  }

  @override
  String pdfGeneratedAt(String time) {
    return 'Tạo lúc $time';
  }

  @override
  String get tplInspection => 'Kiểm tra / QC';

  @override
  String get tplRealEstate => 'Bất động sản';

  @override
  String get tplSecurity => 'Tuần tra / bảo vệ';

  @override
  String versionLabel(String version) {
    return 'Phiên bản $version';
  }

  @override
  String updateAvailable(String version) {
    return 'Có phiên bản mới $version';
  }

  @override
  String get downloadUpdate => 'Tải bản cập nhật';

  @override
  String get releaseNotes => 'Có gì mới';

  @override
  String get upToDate => 'Bạn đang dùng bản mới nhất';

  @override
  String get updateCheckFailed => 'Không kiểm tra được (mất kết nối?)';

  @override
  String get checkForUpdates => 'Kiểm tra cập nhật';

  @override
  String get updateCheckNote =>
      'Chỉ kết nối GitHub khi bạn bấm nút. Không gửi thông tin nào về bạn.';
}
