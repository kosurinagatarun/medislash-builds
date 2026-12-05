/// API endpoint constants mirroring website `ApiControllers.js` usage.
abstract final class ApiEndpoints {
  static const String configurations = 'get_configurations';
  /// Dedicated app version gate (preferred when backend ships it).
  static const String appConfig = 'app-config';
  static const String appConfigAlt = 'public/app-config';
  static const String paymentGateways = 'get_all_active_payment_gateways';
  static const String paymentModes = 'public/payment-modes';
  static const String sendLoginOtp = 'send_login_otp';
  static const String loginPhone = 'login_phone';
  static const String reLoginPhone = 're_login_phone';
  static const String addUser = 'add_user';
  static const String updateUser = 'update_user';
  static const String getUser = 'get_user';
  static String userNotifications(String userId, String createdAt) =>
      'get_user_notification/date/$userId/${Uri.encodeComponent(createdAt)}';
  static String userNotificationSeenStatus(String userId) =>
      'users_notification_seen_status/$userId';
  static const String getDoctors = 'get_doctor';
  static const String getDepartmentsActive = 'get_department_active';
  static const String getDepartmentsHome = 'get_department_home';
  static const String getDepartments = 'get_department';
  static const String getClinics = 'get_clinic';
  static const String getBanners = 'get_banner';
  static const String getAppointments = 'get_appointments';
  static const String addAppointment = 'add_appointment';
  static const String getBookedTimeSlots = 'get_booked_time_slots';
  static const String addAppointmentCallbackRequest = 'add_appointment_callback_request';
  static const String getAppointment = 'get_appointment';
  static String appointmentVideoSession(String appointmentId) =>
      'appointments/$appointmentId/video-session';
  static String appointmentVideoPresenceJoin(String appointmentId) =>
      'appointments/$appointmentId/video-presence/join';
  static String appointmentVideoPresenceLeave(String appointmentId) =>
      'appointments/$appointmentId/video-presence/leave';
  static const String updateAppointmentPaid = 'update_appointment_to_paid';
  static const String appointmentRescheduled = 'appointment_rescheduled';
  static const String appointmentCancellation = 'appointment_cancellation';
  static const String deleteAppointmentCancellation = 'delete_appointment_cancellation';
  static String appointmentCancelReqHistory(String appointmentId) =>
      'get_appointment_cancel_req/appointment/$appointmentId';
  static const String getDoctorReviews = 'get_all_doctor_review';
  static const String addDoctorReview = 'add_doctor_review';
  static const String getDoctorQuestionsPublic = 'get_doctor_questions_public';
  static const String getFamilyMembers = 'get_family_members/user';
  static const String addFamilyMember = 'add_family_member';
  static const String updateFamilyMember = 'update_family_member';
  static const String deleteFamilyMember = 'delete_family_member';
  static const String getVitals = 'get_vitals/user';
  static const String getVitalsByFamilyMemberType = 'get_vitals_family_member_id_type';
  static const String addVitals = 'add_vitals';
  static const String updateVitals = 'update_vitals';
  static const String deleteVitals = 'delete_vitals';
  static const String getPrescriptions = 'get_prescription';
  static const String getFiles = 'get_patient_file';
  static String healthTimeline(String userId) => 'patients/$userId/health-timeline';
  static const String myDoctorQuestions = 'my_doctor_questions';
  static const String doctorQuestionThread = 'doctor_question_thread';
  static const String addDoctorQuestion = 'add_doctor_question';
  static const String addDoctorQuestionReply = 'add_doctor_question_reply';
  static const String addPlatformQuestion = 'add_platform_question';
  static const String myPlatformQuestions = 'my_platform_questions';
  static const String platformQuestionThread = 'platform_question_thread';
  static const String addPlatformQuestionReply = 'add_platform_question_reply';
  static const String addSecondOpinion = 'add_second_opinion_submission';
  static const String addAmbulanceRequest = 'add_ambulance_request';
  static const String addHomeCareRequest = 'add_home_care_request';
  static const String publicHomeCarePackages = 'public/home-care-packages';
  /// Homepage trusted-partner logo marquee (website hero partners strip).
  static const String publicPartnerLogos = 'public/partner-logos';
  static const String addContactUs = 'add_contact_us_form_data';
  static const String getFaq = 'get_faq';
  static const String getTestimonials = 'get_testimonial';
  static const String deleteMyAccount = 'delete_my_account';
  static const String getWebPage = 'get_web_page/page';
  static const String getAllTransactions = 'get_all_transaction';
  static const String siteSearchSuggestions = 'public/site-search/suggestions';
  static const String diagnosticCentres = 'diagnostic-centres';
  static const String diagnosticTests = 'diagnostic-tests';
  static const String diagnosticOrders = 'diagnostic-orders';
  static const String diagnosticAppointments = 'diagnostic-appointments';

  /// Paginated catalogue for a centre (website offerings).
  static String diagnosticCentreTests(String idOrSlug) =>
      'diagnostic-centres/$idOrSlug/tests';

  static String diagnosticCentrePackages(String idOrSlug) =>
      'public/diagnostic-centres/$idOrSlug/packages';

  static String diagnosticSuggestedSlots(String idOrSlug) =>
      'diagnostic-centres/$idOrSlug/suggested-slots';

  static const String validateCoupon = 'get_validate';
  static const String createRzOrder = 'create_rz_order';
  static const String createCfOrder = 'create_cf_order';
  static const String verifyCfPayment = 'verify_cf_payment';
  static const String reportFailedBooking = 'report_failed_booking';
  static const String getCurrentCity = 'get_current_city';
  static const String getCities = 'get_city';
  static const String getLabTests = 'get_lab_test';
  static const String getProducts = 'get_product';
  static const String getProductCategories = 'get_product_cat';
  static const String getCart = 'get_cart/user';
  static const String addCart = 'add_cart';
  static const String deleteCart = 'cart/delete';
  static const String addCartOrder = 'add_cart_order';
  static const String getOrdersItem = 'get_orders_item';
}
