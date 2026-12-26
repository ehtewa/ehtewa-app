import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ترجمة بسيطة: كل نص ليه مفتاح، والجدول تحت فيه العربي والإنجليزي.
String _current = 'ar';
String get currentLang => _current;

/// ترجمة مباشرة من العربي للإنجليزي — بتشتغل من غير context.
String tr(String ar) {
  if (_current == 'ar') return ar;
  return _ar2en[ar] ?? _ar2enExtra[ar] ?? ar;
}

class L {
  final String code;
  const L(this.code);

  static const List<String> supported = ['ar', 'en'];

  static L of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LangScope>();
    return L(scope?.notifier?.code ?? 'ar');
  }

  bool get isAr => code == 'ar';

  String t(String key) {
    final entry = _table[key];
    if (entry == null) return key;
    return entry[code] ?? entry['ar'] ?? key;
  }
}

class LangController extends ChangeNotifier {
  String _code = 'ar';
  String get code => _code;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('lang');
    if (saved != null && L.supported.contains(saved)) {
      _code = saved;
      _current = saved;
      notifyListeners();
    }
  }

  Future<void> set(String value) async {
    if (!L.supported.contains(value) || value == _code) return;
    _code = value;
    _current = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lang', value);
  }
}

class LangScope extends InheritedNotifier<LangController> {
  const LangScope({super.key, required LangController controller, required super.child})
      : super(notifier: controller);

  static LangController? controllerOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LangScope>();
    return scope?.notifier;
  }

  static String codeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LangScope>();
    return scope?.notifier?.code ?? 'ar';
  }
}

const Map<String, String> _ar2en = {
  'اكتب إيميل صح.': 'Enter a valid email.',
  'الباسورد ٦ حروف على الأقل.': 'Password must be at least 6 characters.',
  'اكتب إيميلك الأول عشان نبعت رابط تغيير الباسورد.': 'Enter your email first so we can send the reset link.',
  'بعتنالك رابط تغيير الباسورد على الإيميل.': 'A password reset link was sent to your email.',
  'احتواء': 'Ehtewa',
  'فيديوهات رقص، جيم، وصور — محتوى مجاني ومحتوى للمشتركين': 'Dance videos, gym and photos — free and subscriber content',
  'الإيميل': 'Email',
  'الباسورد': 'Password',
  '٦ حروف على الأقل': 'At least 6 characters',
  'إنشاء الحساب': 'Create account',
  'دخول': 'Sign in',
  'عندك حساب؟ ادخل': 'Have an account? Sign in',
  'معندكش حساب؟ اعمل حساب جديد': 'No account? Create one',
  'نسيت الباسورد؟': 'Forgot password?',
  'بإنشاء حساب أنت موافق على إن المحتوى للمشتركين محمي ومينفعش يتنشر.': 'By signing up you agree that subscriber content is protected and must not be shared.',
  'الكل': 'All',
  'مجاني': 'Free',
  'مشتركين': 'Subscribers',
  'الأحدث': 'Latest',
  'البحث هيتضاف في التحديث الجاي.': 'Search is coming in a future update.',
  'الفيديوهات': 'Videos',
  'مفيش فيديوهات هنا': 'No videos here',
  'جرّب فلتر تاني أو استنى محتوى جديد.': 'Try another filter or wait for new content.',
  'إغلاق': 'Close',
  'الصور': 'Photos',
  'مفيش صور لسه': 'No photos yet',
  'الصور هتنزل هنا أول ما تتضاف.': 'Photos will appear here once added.',
  'الصورة كبيرة — جرّب صورة تانية أصغر.': 'Image too large — try a smaller one.',
  'مش قادر يفتح الصور. جرّب تاني.': 'Could not open photos. Try again.',
  'ارفع صورة التحويل الأول.': 'Upload the receipt first.',
  'وصلنا طلبك. أول ما الأدمن يراجعه اشتراكك هيتفعّل.': 'Request received. It activates after review.',
  'الطلب مبعتش — جرّب تاني.': 'Could not send — try again.',
  'اشتراكك شغال': 'Your subscription is active',
  'اشترك في احتواء': 'Subscribe to Ehtewa',
  'افتح كل الفيديوهات والصور المقفولة والمحتوى الجديد أول ما ينزل': 'Unlock all locked videos, photos and new content',
  'طلب اشتراكك تحت المراجعة. هيتفعّل بعد ما الأدمن يتأكد من التحويل.': 'Your request is under review. It activates once the admin verifies the transfer.',
  'الدفع بإنستاباي': 'Pay with InstaPay',
  'اتنسخ.': 'Copied.',
  'نسخ': 'Copy',
  'ارفع صورة التحويل': 'Upload receipt',
  'تغيير': 'Change',
  'اشترك الآن': 'Subscribe now',
  'بعد التحويل هتفتح الشاشات المقفولة على طول بعد موافقة الإدارة.': 'Locked screens unlock right after approval.',
  'رجوع': 'Back',
  'الرسالة مبعتتش — جرّب تاني.': 'Message not sent — try again.',
  'إدارة احتواء': 'Ehtewa support',
  'بترد عليك في أقرب وقت': 'We reply as soon as we can',
  'ابدأ الكلام': 'Start the conversation',
  'اسأل عن الاشتراك أو أي حاجة في احتواء.': 'Ask about subscriptions or anything else.',
  'اكتب رسالتك...': 'Type your message...',
  'الإشعارات هتتضاف في التحديث الجاي.': 'Notifications are coming in a future update.',
  'أهلًا بيك في احتواء': 'Welcome to Ehtewa',
  'جديد النهاردة جاهز... ابدأ من هنا': 'Today\'s new content is ready — start here',
  'الجديد': 'New',
  'مفيش فيديوهات لسه': 'No videos yet',
  'أول ما محتوى ينزل هيظهر هنا.': 'New content will show up here.',
  'الأكثر مشاهدة': 'Most watched',
  'ابدأ': 'Start',
  'محتوى للمشتركين': 'Subscribers only',
  'مقفول': 'Locked',
  'جديد': 'New',
  'مشتركين دلوقتي': 'Subscribers',
  'شارك التطبيق': 'Share the app',
  'شارك احتواء مع صحابك': 'Share Ehtewa with friends',
  'شارك': 'Share',
  'نص رسالة المشاركة': 'Share message',
  'لينك تحميل التطبيق': 'App download link',
  'صورة من احتواء': 'Photo from Ehtewa',
  'العام': 'Public',
  'الخاص': 'Private',
  'صورة': 'Photo',
  'فيديو': 'Video',
  'حظر': 'Block',
  'إبلاغ': 'Report',
  'اتحظر': 'Blocked',
  'اتبلّغ': 'Reported',
  'ابعت رسالة خاصة': 'Send a private message',
  'بيكتب': 'is typing',
  'بيكتب دلوقتي...': 'typing...',
  'اتقرأت': 'Read',
  'مفيش محادثات خاصة': 'No private chats',
  'دوس على اسم أي حد في الشات العام وابعتله رسالة خاصة': 'Tap a name in the public chat to message them',
  'مفيش رسايل لسه': 'No messages yet',
  'مفيش رسايل في المحادثة دي': 'No messages in this chat',
  'محادثة خاصة': 'Private chat',
  'الشات الخاص متوقف حاليًا': 'Private chat is off',
  'تقدر تتكلم مع الإدارة من المحادثة اللي تحت': 'You can still message the admin below',
  'المستخدم ده مش بيستقبل رسايل منك': 'This user is not receiving your messages',
  'البلاغات': 'Reports',
  'بلاغات المستخدمين': 'User reports',
  'مفيش بلاغات': 'No reports',
  'أي بلاغ من المستخدمين هيظهر هنا': 'Reports from users appear here',
  'مفتوح': 'open',
  'اتقفل': 'closed',
  'إغلاق البلاغ': 'Close report',
  'الشات الخاص مفعّل': 'Private chat enabled',
  'لو قفلته، المستخدمين مش هيقدروا يبعتوا رسايل خاصة لبعض': 'If off, users cannot message each other',
};

const Map<String, Map<String, String>> _table = {
  'app_name': {'ar': 'احتواء', 'en': 'Ehtewa'},
  'tagline': {
    'ar': 'فيديوهات رقص، جيم، وصور — محتوى مجاني ومحتوى للمشتركين',
    'en': 'Dance videos, gym and photos — free and subscriber content',
  },
  'home': {'ar': 'الرئيسية', 'en': 'Home'},
  'videos': {'ar': 'فيديوهات', 'en': 'Videos'},
  'photos': {'ar': 'صور', 'en': 'Photos'},
  'gym': {'ar': 'چيم', 'en': 'Gym'},
  'chat': {'ar': 'شات', 'en': 'Chat'},
  'profile': {'ar': 'حسابي', 'en': 'Profile'},
  'feed_empty': {'ar': 'مفيش منشورات لسه', 'en': 'No posts yet'},
  'feed_empty_sub': {'ar': 'أول منشور ينزل هيظهر هنا لكل المشتركين', 'en': 'The first post shows up here for everyone'},
  'feed_first': {'ar': 'اكتب أول منشور', 'en': 'Write the first post'},
  'profile_no_posts': {'ar': 'مفيش منشورات', 'en': 'No posts'},
  'profile_no_posts_me': {'ar': 'اضغط + في الفيد واكتب أول منشور ليك', 'en': 'Tap + in the feed to write your first post'},
  'profile_no_posts_other': {'ar': 'المستخدم ده لسه منزلش حاجة', 'en': 'This user has not posted yet'},
  'admin_posts': {'ar': 'المنشورات', 'en': 'Posts'},
  'stories': {'ar': 'قصص تاريخية', 'en': 'History stories'},
  'stories_admin_list': {'ar': 'القصص المضافة', 'en': 'Added stories'},
  'welcome': {'ar': 'أهلًا بيك في احتواء', 'en': 'Welcome to Ehtewa'},
  'welcome_sub': {'ar': 'كل جديد بينزل هنا أول ما يترفع', 'en': 'Everything new shows up here first'},
  'new_section': {'ar': 'الجديد', 'en': 'New'},
  'most_watched': {'ar': 'الأكثر مشاهدة', 'en': 'Most watched'},
  'all': {'ar': 'الكل', 'en': 'All'},
  'free': {'ar': 'مجاني', 'en': 'Free'},
  'subscribers': {'ar': 'مشتركين', 'en': 'Subscribers'},
  'latest': {'ar': 'الأحدث', 'en': 'Latest'},
  'locked': {'ar': 'مقفول', 'en': 'Locked'},
  'new_badge': {'ar': 'جديد', 'en': 'New'},
  'views': {'ar': 'مشاهدة', 'en': 'views'},
  'no_videos': {'ar': 'مفيش فيديوهات لسه', 'en': 'No videos yet'},
  'no_videos_sub': {'ar': 'أول ما محتوى ينزل هيظهر هنا', 'en': 'New content will show up here'},
  'no_photos': {'ar': 'مفيش صور لسه', 'en': 'No photos yet'},
  'no_photos_sub': {'ar': 'الصور هتنزل هنا أول ما تتضاف', 'en': 'Photos will appear here'},
  'no_gym': {'ar': 'مفيش فيديوهات چيم لسه', 'en': 'No gym videos yet'},
  'no_gym_sub': {'ar': 'هننزل تمارين أول ما تتضاف', 'en': 'Gym videos will appear here'},
  'subscribers_only': {'ar': 'محتوى للمشتركين', 'en': 'Subscribers only'},
  'open_with_sub': {'ar': 'افتح بالاشتراك', 'en': 'Unlock with subscription'},
  'subscribe_now': {'ar': 'اشترك الآن', 'en': 'Subscribe now'},
  'subscribe_title': {'ar': 'اشترك في احتواء', 'en': 'Subscribe to Ehtewa'},
  'subscribe_sub': {
    'ar': 'افتح كل الفيديوهات والصور المقفولة والمحتوى الجديد أول ما ينزل',
    'en': 'Unlock all locked videos, photos and new content',
  },
  'active_until': {'ar': 'اشتراكك شغال — باقي', 'en': 'Active — '},
  'days': {'ar': 'يوم', 'en': 'days left'},
  'week': {'ar': 'أسبوع', 'en': 'One week'},
  'week_sub': {'ar': 'اشتراك أسبوع، مش بيتجدد لوحده', 'en': 'One week, no auto-renew'},
  'two_weeks': {'ar': 'أسبوعين', 'en': 'Two weeks'},
  'two_weeks_sub': {'ar': 'أوفر — ٣٥٠ بدل ٤٠٠', 'en': 'Better value — 350 instead of 400'},
  'egp': {'ar': 'ج.م', 'en': 'EGP'},
  'pay_instapay': {'ar': 'الدفع بإنستاباي', 'en': 'Pay with InstaPay'},
  'copy': {'ar': 'نسخ', 'en': 'Copy'},
  'copied': {'ar': 'اتنسخ', 'en': 'Copied'},
  'transfer_hint': {
    'ar': 'حوّل المبلغ على العنوان ده، وبعدها ارفع صورة التحويل تحت.',
    'en': 'Transfer the amount to this address, then upload the receipt below.',
  },
  'upload_receipt': {'ar': 'ارفع صورة التحويل', 'en': 'Upload receipt'},
  'change': {'ar': 'تغيير', 'en': 'Change'},
  'pending_review': {
    'ar': 'طلب اشتراكك تحت المراجعة. هيتفعّل بعد ما الأدمن يتأكد من التحويل.',
    'en': 'Your request is under review. It activates once the admin verifies the transfer.',
  },
  'after_transfer': {
    'ar': 'بعد التحويل هتفتح الشاشات المقفولة على طول بعد موافقة الإدارة.',
    'en': 'Locked content unlocks right after the admin approves.',
  },
  'back': {'ar': 'رجوع', 'en': 'Back'},
  'email': {'ar': 'الإيميل', 'en': 'Email'},
  'password': {'ar': 'الباسورد', 'en': 'Password'},
  'sign_in': {'ar': 'دخول', 'en': 'Sign in'},
  'sign_up': {'ar': 'إنشاء الحساب', 'en': 'Create account'},
  'have_account': {'ar': 'عندك حساب؟ ادخل', 'en': 'Have an account? Sign in'},
  'no_account': {'ar': 'معندكش حساب؟ اعمل حساب جديد', 'en': 'No account? Create one'},
  'forgot': {'ar': 'نسيت الباسورد؟', 'en': 'Forgot password?'},
  'reset_sent': {'ar': 'بعتنالك رابط تغيير الباسورد على الإيميل.', 'en': 'A reset link was sent to your email.'},
  'err_email': {'ar': 'اكتب إيميل صح.', 'en': 'Enter a valid email.'},
  'err_password': {'ar': 'الباسورد ٦ حروف على الأقل.', 'en': 'Password must be at least 6 characters.'},
  'err_upload_first': {'ar': 'ارفع صورة التحويل الأول.', 'en': 'Upload the receipt first.'},
  'err_image_big': {'ar': 'الصورة كبيرة — جرّب صورة تانية أصغر.', 'en': 'Image too large — try a smaller one.'},
  'err_send': {'ar': 'الطلب مبعتش — جرّب تاني.', 'en': 'Could not send — try again.'},
  'sent_ok': {'ar': 'وصلنا طلبك. أول ما الأدمن يراجعه اشتراكك هيتفعّل.', 'en': 'Request received. It activates after review.'},
  'admin_panel': {'ar': 'لوحة الأدمن', 'en': 'Admin panel'},
  'sign_out': {'ar': 'تسجيل خروج', 'en': 'Sign out'},
  'account': {'ar': 'حسابك', 'en': 'Your account'},
  'not_subscribed': {'ar': 'مشتركش لسه — المحتوى المقفول محتاج اشتراك', 'en': 'Not subscribed — locked content needs a subscription'},
  'subscribe_cta': {'ar': 'اشترك في احتواء', 'en': 'Subscribe to Ehtewa'},
  'language': {'ar': 'اللغة', 'en': 'Language'},
  'arabic': {'ar': 'عربي', 'en': 'Arabic'},
  'english': {'ar': 'إنجليزي', 'en': 'English'},
  'like': {'ar': 'إعجاب', 'en': 'Like'},
  'save': {'ar': 'حفظ', 'en': 'Save'},
  'saved': {'ar': 'محفوظ', 'en': 'Saved'},
  'share': {'ar': 'مشاركة', 'en': 'Share'},
  'comments': {'ar': 'التعليقات', 'en': 'Comments'},
  'no_comments': {'ar': 'مفيش تعليقات — كن أول واحد يعلّق', 'en': 'No comments yet — be the first'},
  'add_comment': {'ar': 'أضف تعليق...', 'en': 'Add a comment...'},
  'send': {'ar': 'إرسال', 'en': 'Send'},
  'delete': {'ar': 'حذف', 'en': 'Delete'},
  'download': {'ar': 'تحميل', 'en': 'Download'},
  'downloaded': {'ar': 'محفوظ على الجهاز', 'en': 'Downloaded'},
  'downloading': {'ar': 'بيتحمل...', 'en': 'Downloading...'},
  'remove_download': {'ar': 'مسح التحميل', 'en': 'Remove download'},
  'resume_hint': {'ar': 'هيكمل من حيث وقفت', 'en': 'Resumes where you stopped'},
  'favorites': {'ar': 'المفضلة', 'en': 'Favorites'},
  'no_favorites': {'ar': 'مفيش حاجة في المفضلة', 'en': 'Nothing saved yet'},
  'invite_code': {'ar': 'كود دعوة', 'en': 'Invite code'},
  'redeem': {'ar': 'تفعيل', 'en': 'Redeem'},
  'invite_ok': {'ar': 'الكود اتفعّل، اشتراكك اتزود.', 'en': 'Code redeemed, your subscription was extended.'},
  'invite_bad': {'ar': 'الكود مش صح أو استخدم قبل كده.', 'en': 'Invalid or already used code.'},
  'admin_videos': {'ar': 'فيديوهات', 'en': 'Videos'},
  'admin_payments': {'ar': 'المدفوعات', 'en': 'Payments'},
  'admin_messages': {'ar': 'الرسائل', 'en': 'Messages'},
  'admin_settings': {'ar': 'إعدادات', 'en': 'Settings'},
  'admin_invites': {'ar': 'أكواد الدعوة', 'en': 'Invite codes'},
  'admin_users': {'ar': 'المستخدمين', 'en': 'Users'},
  'users_stats': {'ar': 'إحصائيات التسجيل', 'en': 'Sign-up stats'},
  'users_total': {'ar': 'إجمالي المسجلين', 'en': 'Total users'},
  'users_today': {'ar': 'سجلوا النهاردة', 'en': 'Joined today'},
  'users_subs': {'ar': 'مشتركين دلوقتي', 'en': 'Active subscribers'},
  'users_last10': {'ar': 'آخر ١٠ تسجيلات', 'en': 'Last 10 sign-ups'},
  'users_none': {'ar': 'مفيش مستخدمين لسه', 'en': 'No users yet'},
  'users_none_sub': {'ar': 'أول ما حد يسجل هيظهر هنا', 'en': 'The first sign-up shows here'},
  'users_error': {'ar': 'مش قادر أجيب البيانات — جرّب تاني', 'en': 'Could not load data — try again'},
  'users_sub_badge': {'ar': 'مشترك', 'en': 'Sub'},
  'add_video': {'ar': 'إضافة فيديو', 'en': 'Add video'},
  'pick_video': {'ar': 'اختار فيديو من الموبايل', 'en': 'Pick a video from your phone'},
  'video_title': {'ar': 'العنوان', 'en': 'Title'},
  'video_desc': {'ar': 'الوصف', 'en': 'Description'},
  'thumbnail': {'ar': 'الصورة المصغرة', 'en': 'Thumbnail'},
  'thumb_auto': {'ar': 'هتتاخد من الفيديو تلقائيًا', 'en': 'Taken from the video automatically'},
  'compress_note': {'ar': 'بيتضغط على ٧٢٠ قبل الرفع', 'en': 'Compressed to 720p before upload'},
  'upload': {'ar': 'رفع', 'en': 'Upload'},
  'uploading': {'ar': 'بيرفع...', 'en': 'Uploading...'},
  'upload_done': {'ar': 'الفيديو اترفع واتحفظ.', 'en': 'Video uploaded and saved.'},
  'upload_failed': {'ar': 'الرفع فشل — جرّب تاني.', 'en': 'Upload failed — try again.'},
  'free_switch': {'ar': 'مجاني', 'en': 'Free'},
  'type_dance': {'ar': 'رقص', 'en': 'Dance'},
  'type_gym': {'ar': 'چيم', 'en': 'Gym'},
  'existing_videos': {'ar': 'الفيديوهات الحالية', 'en': 'Current videos'},
  'approve': {'ar': 'موافقة وتفعيل', 'en': 'Approve'},
  'reject': {'ar': 'رفض', 'en': 'Reject'},
  'no_payments': {'ar': 'مفيش طلبات دفع', 'en': 'No payment requests'},
  'no_messages': {'ar': 'مفيش رسايل', 'en': 'No messages'},
  'no_invites': {'ar': 'مفيش أكواد', 'en': 'No codes yet'},
  'create_invite': {'ar': 'إنشاء كود', 'en': 'Create code'},
  'invite_days': {'ar': 'عدد الأيام', 'en': 'Days'},
  'instapay_address': {'ar': 'عنوان إنستاباي', 'en': 'InstaPay address'},
  'whatsapp_number': {'ar': 'رقم واتساب للدعم', 'en': 'Support WhatsApp'},
  'save_settings': {'ar': 'حفظ', 'en': 'Save'},
  'settings_saved': {'ar': 'الإعدادات اتحفظت.', 'en': 'Settings saved.'},
  'chat_title': {'ar': 'إدارة احتواء', 'en': 'Ehtewa support'},
  'chat_sub': {'ar': 'بترد عليك في أقرب وقت', 'en': 'We reply as soon as we can'},
  'chat_empty': {'ar': 'ابدأ الكلام', 'en': 'Start the conversation'},
  'chat_empty_sub': {'ar': 'اسأل عن الاشتراك أو أي حاجة في احتواء.', 'en': 'Ask about subscriptions or anything else.'},
  'write_message': {'ar': 'اكتب رسالتك...', 'en': 'Type your message...'},
  'reply': {'ar': 'رد على العضو...', 'en': 'Reply...'},
  'retry': {'ar': 'جرّب تاني', 'en': 'Try again'},
  'server_error': {'ar': 'التطبيق مش قادر يوصل للسيرفر', 'en': 'Cannot reach the server'},
  'video_error': {'ar': 'مش قادر يشغّل الفيديو. اتأكد من النت.', 'en': 'Cannot play the video. Check your connection.'},
  'video_missing': {'ar': 'الفيديو مش متاح دلوقتي.', 'en': 'Video unavailable right now.'},
  'admin_only_hint': {'ar': 'وصلت للفيديو كـ أدمن', 'en': 'You are viewing as admin'},
  'notifications': {'ar': 'إشعارات', 'en': 'Notifications'},
  'notifications_soon': {'ar': 'الإشعارات هتتضاف قريب.', 'en': 'Notifications coming soon.'},
  'ok': {'ar': 'تمام', 'en': 'OK'},
  'close': {'ar': 'إغلاق', 'en': 'Close'},
  'confirm_delete': {'ar': 'متأكد إنك عايز تحذف؟', 'en': 'Delete this?'},
  'cancel': {'ar': 'إلغاء', 'en': 'Cancel'},
};

/// ترجمة النصوص الجديدة (الفيد والصفحة الشخصية والإعدادات).
const Map<String, String> _ar2enExtra = {
  'منشور جديد': 'New post',
  'نشر': 'Post',
  'اكتب حاجة...': 'Write something...',
  'صورة': 'Photo',
  'فيديو': 'Video',
  'فيديو جاهز للرفع': 'Video ready to upload',
  'صورة جاهزة للرفع': 'Photo ready to upload',
  'أي حد في احتواء هيشوف المنشور في الفيد.': 'Everyone in Ehtewa sees this post in the feed.',
  'المنشور اتنشر': 'Post published',
  'المنشور مبعتش — جرّب تاني.': 'Post was not sent — try again.',
  'حذف المنشور؟': 'Delete post?',
  'المنشور هيتشال خالص.': 'The post will be removed for good.',
  'حذف': 'Delete',
  'إلغاء': 'Cancel',
  'إغلاق': 'Close',
  'حجب المنشور': 'Hide post',
  'إظهار المنشور': 'Show post',
  'صفحة صاحب المنشور': 'Poster profile',
  'محجوب': 'Hidden',
  'مشاركة': 'Share',
  'صفحتي': 'My page',
  'الصفحة الشخصية': 'Profile',
  'تعديل الصفحة': 'Edit page',
  'تغيير الصورة': 'Change photo',
  'إضافة غلاف': 'Add cover',
  'تغيير الغلاف': 'Change cover',
  'الاسم': 'Name',
  'اسمك اللي هيظهر': 'The name people see',
  'نبذة': 'Bio',
  'اكتب عن نفسك': 'Tell people about you',
  'حفظ': 'Save',
  'منشور': 'Posts',
  'متابع': 'Followers',
  'يتابع': 'Following',
  'متابعة': 'Follow',
  'متابَع': 'Following',
  'رسالة': 'Message',
  'المنشورات': 'Posts',
  'المنشور': 'Post',
  'التعليق مبعتش — جرّب تاني.': 'Comment was not sent — try again.',
  'اكتب تعليق...': 'Write a comment...',
  'الفيديو مش راضي يفتح': 'This video will not open',
  'الإعدادات': 'Settings',
  'اسمك في الشات': 'Your chat name',
  'اكتب اسمك': 'Type your name',
  'تعديل': 'Edit',
  'مستخدم': 'User',
  'حظر المستخدم': 'Ban user',
  'إلغاء الحظر': 'Unban user',
  'حذف المستخدم': 'Delete user',
  'حظر': 'Ban',
  'المحظورين': 'Banned',
  'حظر المستخدم ده؟': 'Ban this user?',
  'المستخدم مش هيقدر ينشر ولا يبعت رسايل.': 'The user cannot post or send messages.',
  'حذف المستخدم ده؟': 'Delete this user?',
  'منشوراته وصفحته هيتمسحوا، وحسابه هيتحظر.': 'Their posts and page are removed and the account is banned.',
  'اتحظر': 'Banned',
  'اتفك الحظر': 'Unbanned',
  'مفيش منشورات': 'No posts',
  'حجب': 'Hide',
  'إظهار': 'Show',
  'قصص تاريخية': 'History stories',
  'فيديوهات': 'Videos',
  'ضيف قصة من يوتيوب': 'Add a story from YouTube',
  'إضافة': 'Add',
  'القصة اتضافت': 'Story added',
  'اللينك مش يوتيوب. حط لينك فيديو من يوتيوب.': 'That is not a YouTube link. Paste a YouTube video link.',
  'مش قادر يضيف القصة — جرّب تاني.': 'Could not add the story — try again.',
  'مفيش قصص لسه': 'No stories yet',
  'أول قصة تنزل هتظهر هنا.': 'The first story will show up here.',
  'الصق لينك يوتيوب فوق وأول قصة هتظهر هنا.': 'Paste a YouTube link above and the first story appears here.',
  'حذف القصة؟': 'Delete story?',
  'هتتشال من القسم خالص.': 'It will be removed from the section.',
  'مش قادر يجيب القصص': 'Could not load the stories',
  'يوتيوب': 'YouTube',
  'المشاهدة بتتحسب في يوتيوب.': 'Views count on YouTube.',
};
