import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../layout/nexa_native_liquid_glass.dart';
import '../../features/class_agreements/presentation/class_agreements_pages.dart';
import '../../features/class_agreements/presentation/class_cancel_page.dart';
import '../../features/class_agreements/presentation/class_plan_signup_page.dart';
import '../../features/arenas/presentation/arena_booking_confirm_page.dart';
import '../../features/arenas/presentation/arena_booking_pix_page.dart';
import '../../features/arenas/domain/arena_booking_pix_args.dart';
import '../../features/arenas/presentation/booking_blocked_page.dart';
import '../../features/arenas/presentation/arena_detail_page.dart';
import '../../features/arenas/presentation/arena_detail_route_extra.dart';
import '../../features/arenas/presentation/booking_success_page.dart';
import '../../features/arenas/presentation/club_session_detail_page.dart';
import '../../features/arenas/presentation/club_sessions_discovery_page.dart';
import '../../features/arenas/presentation/club_session_pix_page.dart';
import '../../features/arenas/presentation/slots_page.dart';
import '../../features/arenas/domain/arena_booking_confirm_args.dart';
import '../../features/arenas/domain/arena_list_item.dart';
import '../../features/auth/login_page.dart';
import '../../features/auth/forgot_password_page.dart';
import '../../features/auth/register_page.dart';
import '../../features/auth/presentation/role_selection_page.dart';
import '../../features/auth/presentation/auth_loading_page.dart';
import '../../features/organizer/presentation/organizer_home_page.dart';
import '../../features/organizer/presentation/organizer_financial_page.dart';
import '../../features/organizer/presentation/create/organizer_create_chooser_page.dart';
import '../../features/organizer/presentation/tournament_create/steps/tournament_create_categories_page.dart';
import '../../features/organizer/presentation/tournament_create/steps/tournament_create_identity_page.dart';
import '../../features/organizer/presentation/tournament_create/steps/tournament_create_location_page.dart';
import '../../features/organizer/presentation/tournament_create/steps/tournament_create_prizes_page.dart';
import '../../features/organizer/presentation/tournament_create/steps/tournament_create_registration_page.dart';
import '../../features/organizer/presentation/tournament_create/steps/tournament_create_review_page.dart';
import '../../features/organizer/presentation/tournament_create/steps/tournament_create_rules_page.dart';
import '../../features/organizer/presentation/tournament_create/tournament_express_create_page.dart';
import '../../features/organizer/presentation/tournament_create/tournament_published_page.dart';
import '../../features/organizer/presentation/league_create/steps/league_create_identity_page.dart';
import '../../features/organizer/presentation/league_create/steps/league_create_season_page.dart';
import '../../features/organizer/presentation/league_create/steps/league_create_categories_page.dart';
import '../../features/organizer/presentation/league_create/steps/league_create_ranking_page.dart';
import '../../features/organizer/presentation/league_create/steps/league_create_stages_page.dart';
import '../../features/organizer/presentation/league_create/steps/league_create_review_page.dart';
import '../../features/organizer/presentation/league_create/league_published_page.dart';
import '../../features/organizer/presentation/league_stage_create/steps/league_stage_create_location_page.dart';
import '../../features/organizer/presentation/league_stage_create/steps/league_stage_create_categories_page.dart';
import '../../features/organizer/presentation/league_stage_create/steps/league_stage_create_review_page.dart';
import '../../features/organizer/presentation/league_stage_create/league_stage_published_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_detail_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_categories_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_overview_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_financial_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_operations_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_staff_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_reviews_page.dart';
import '../../features/organizer/presentation/story_share/organizer_story_share_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_shell_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_teams_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_payments_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_uniforms_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_seeding_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_generate_bracket_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_format_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_communicate_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_tournament_announce_page.dart';
import '../../features/organizer/presentation/category_ops/organizer_category_bracket_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_center_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_call_queue_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_court_panel_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_court_schedule_grid_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_schedule_pick_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_schedule_time_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_auto_schedule_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_check_in_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_live_table_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_koc_table_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_quick_score_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_validate_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_summary_page.dart';
import '../../features/organizer/presentation/match_ops/organizer_match_insights_page.dart';
import '../../features/tournaments/domain/partner_swap/partner_swap_roster.dart';
import '../../features/tournaments/domain/tournament_registration_navigation.dart';
import '../../features/tournaments/presentation/public_koc_board_page.dart';
import '../../features/tournaments/presentation/public_match_live_page.dart';
import '../../features/arena/domain/arena_manager_booking.dart';
import '../../features/arena/domain/arena_booking_canceled_args.dart';
import '../../features/arena/presentation/arena_booking_canceled_page.dart';
import '../../features/arena/presentation/arena_booking_details_page.dart';
import '../../features/arena/presentation/arena_bookings_page.dart';
import '../../features/arena/presentation/arena_courts_page.dart';
import '../../features/arena/presentation/arena_dashboard_page.dart';
import '../../features/arena/presentation/arena_schedule_page.dart';
import '../../features/arena/presentation/arena_edit_profile_page.dart';
import '../../features/arena/presentation/arena_profile_update_success_page.dart';
import '../../features/arena/presentation/arena_profile_page.dart';
import '../../features/arena/presentation/arena_followers_page.dart';
import '../../features/arena/presentation/arena_occupancy_report_page.dart';
import '../../features/arena/presentation/arena_reviews_management_page.dart';
import '../../features/arena/presentation/arena_availability_settings_page.dart';
import '../../features/arena/presentation/arena_availability_slots_success_page.dart';
import '../../features/arena/presentation/arena_settings_page.dart';
import '../../features/arena/presentation/arena_payments_page.dart';
import '../../features/arena/presentation/plan/arena_plan_page.dart';
import '../../features/arena/presentation/arena_month_goal_page.dart';
import '../../features/arena/presentation/plan/arena_plan_activated_page.dart';
import '../../features/arena/presentation/plan/arena_subscription_pending_page.dart';
import '../../features/arena/presentation/arena_slot_detail_page.dart';
import '../../features/arena/domain/arena_recurring_created_args.dart';
import '../../features/arena/domain/arena_recurring_form_args.dart';
import '../../features/arena/presentation/arena_club_details_page.dart';
import '../../features/arena/presentation/arena_club_form_page.dart';
import '../../features/arena/presentation/arena_club_session_page.dart';
import '../../features/arena/presentation/arena_clubs_page.dart';
import '../../features/arena/presentation/aulas/arena_class_attendance_page.dart';
import '../../features/arena/presentation/aulas/arena_class_charges_page.dart';
import '../../features/arena/presentation/aulas/arena_class_messages_page.dart';
import '../../features/arena/presentation/aulas/arena_class_enroll_page.dart';
import '../../features/arena/presentation/aulas/arena_class_payouts_page.dart';
import '../../features/arena/presentation/aulas/arena_class_student_page.dart';
import '../../features/arena/presentation/aulas/arena_class_teacher_payout_page.dart';
import '../../features/arena/presentation/aulas/arena_classes_page.dart';
import '../../features/arena/presentation/professionals/arena_professional_detail_page.dart';
import '../../features/arena/presentation/professionals/arena_professionals_page.dart';
import '../../features/arena/presentation/arena_recurring_details_page.dart';
import '../../features/arena/presentation/arena_recurring_created_success_page.dart';
import '../../features/arena/presentation/arena_recurring_form_page.dart';
import '../../features/arena/presentation/arena_recurring_list_page.dart';
import '../../features/arena/presentation/arena_shell_page.dart';
import '../../features/arena/presentation/comandas/arena_comandas_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_new_type_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_link_booking_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_customer_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_review_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_opened_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_detail_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_quick_add_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_payment_page.dart';
import '../../features/arena/presentation/comandas/arena_comanda_closed_page.dart';
import '../../features/arena/domain/comandas/arena_comanda_created_args.dart';
import '../../features/arena/domain/comandas/arena_comanda_closed_args.dart';
import '../../features/arena/presentation/products/arena_product_form_page.dart';
import '../../features/arena/presentation/products/arena_product_deleted_page.dart';
import '../../features/arena/domain/products/arena_product_delete_args.dart';
import '../../features/arena/domain/products/arena_stock_movement_registered_args.dart';
import '../../features/arena/presentation/products/arena_stock_movement_registered_page.dart';
import '../../features/arena/presentation/products/arena_products_list_page.dart';
import '../../features/arena/presentation/products/arena_restock_page.dart';
import '../../features/arena/presentation/products/arena_stock_alerts_page.dart';
import '../../features/arena/domain/arena_slot_detail_args.dart';
import '../../features/arenas/presentation/arena_booking_navigation.dart' show selectAthleteShellAgendaTab;
import '../../features/athlete_training/presentation/athlete_training_routes.dart';
import '../../features/athlete/onboarding/domain/onboarding_credential_motion.dart';
import '../../features/athlete/onboarding/presentation/athlete_onboarding_opening_page.dart';
import '../../features/athlete/onboarding/presentation/steps/athlete_onboarding_level_step.dart';
import '../../features/athlete/onboarding/presentation/steps/athlete_onboarding_profile_step.dart';
import '../../features/athlete/presentation/lesson_payment/lesson_payment_confirmed_page.dart';
import '../../features/athlete/presentation/lesson_payment/lesson_payment_receipt_page.dart';
import '../../features/athlete/presentation/athlete_complete_profile_page.dart';
import '../../features/athlete/presentation/athlete_edit_profile_page.dart';
import '../../features/athlete/presentation/athlete_profile_goals_page.dart';
import '../../features/athlete/presentation/booking_invite_page.dart';
import '../../features/arenas/presentation/booking_share_payment_page.dart';
import '../../features/arenas/presentation/lancar_placar/lancar_placar_route_page.dart';
import '../../features/arenas/presentation/pelada_detail_page.dart';
import '../../features/arenas/presentation/peladas_list.dart';
import '../../features/friendly_match/presentation/friendly_match_detail_page.dart';
import '../../features/friendly_match/presentation/friendly_match_hub_page.dart';
import '../../features/friendly_match/presentation/friendly_match_invite_builder_page.dart';
import '../../features/athlete/presentation/achievements/athlete_achievements_page.dart';
import '../../features/athlete/presentation/athlete_profile_page.dart';
import '../../features/athlete/presentation/athlete_settings_page.dart';
import '../../features/athlete/presentation/athlete_referral_page.dart';
import '../../features/app_guide/presentation/app_guide_page.dart';
import '../../features/app_guide/presentation/app_guide_topic_page.dart';
import '../../features/year_recap/presentation/year_recap_page.dart';
import '../../features/birthday_gift/presentation/birthday_gift_page.dart';
import '../../features/app_news/domain/app_news.dart';
import '../../features/app_news/domain/app_news_logic.dart';
import '../../features/app_news/presentation/app_news_detail_page.dart';
import '../../features/app_news/presentation/app_news_page.dart';
import '../../features/app_news/presentation/app_news_stories_page.dart';
import '../../features/blog/presentation/blog_feed_page.dart';
import '../../features/blog/presentation/blog_library_page.dart';
import '../../features/blog/presentation/blog_post_page.dart';
import '../../features/benefits_club/domain/benefit_event.dart';
import '../../features/benefits_club/presentation/benefit_partner_page.dart';
import '../../features/benefits_club/presentation/benefits_club_page.dart';
import '../../features/benefits_club/presentation/my_benefits_page.dart';
import '../../features/benefits_club/presentation/benefits_search_page.dart';
import '../../features/benefits_club/presentation/partner_lead_form_page.dart';
import '../../features/cashback/presentation/cashback_page.dart';
import '../../features/ladder/presentation/ladder_group_page.dart';
import '../../features/ladder/presentation/ladder_list_page.dart';
import '../../features/ladder/presentation/ladder_page.dart';
import '../../features/raffle/presentation/raffle_detail_page.dart';
import '../../features/raffle/presentation/raffle_list_page.dart';
import '../../features/weather/presentation/booking_weather_choice_page.dart';
import '../../features/athlete/presentation/widgets/arena_review/arena_review_route.dart';
import '../../features/athlete/presentation/athlete_waitlist_page.dart';
import '../../features/athlete/presentation/athlete_calendar_sync_page.dart';
import '../../features/athlete/presentation/booking_details_by_id_page.dart';
import '../../features/athlete_billing/presentation/athlete_billing_routes.dart';
import '../../features/payment_card/presentation/payment_card_routes.dart';
import '../../features/arena_contract/presentation/my_arena_contract_page.dart';
import '../../features/schedule_plans/presentation/schedule_plans_routes.dart';
import '../../features/weather/presentation/weather_credits_page.dart';
import '../../features/squad/presentation/squad_benefits_page.dart';
import '../../features/squad/presentation/squad_earnings_page.dart';
import '../../features/squad/presentation/squad_invite_page.dart';
import '../../features/squad/presentation/squad_page.dart';
import '../../features/squad/presentation/squad_ranking_page.dart';
import '../../features/squad/presentation/squad_share_page.dart';
import '../../features/professor_links/presentation/professor_link_detail_page.dart';
import '../../features/professor_links/presentation/professor_link_request_sent_page.dart';
import '../../features/athlete/presentation/teacher_class_attendance_page.dart';
import '../../features/athlete/presentation/class_story_tag_page.dart';
import '../../features/professor_mode/domain/professor_lesson_plans.dart'
    show LessonPlanContent, LessonPlanKind;
import '../../features/professor_mode/presentation/lesson_plans/athlete_lesson_plan_pages.dart';
import '../../features/professor_mode/presentation/lesson_plans/lesson_live_page.dart';
import '../../features/professor_mode/presentation/lesson_plans/lesson_plan_editor_page.dart';
import '../../features/professor_mode/presentation/lesson_plans/lesson_review_page.dart';
import '../../features/professor_mode/presentation/lesson_plans/lesson_plans_page.dart';
import '../../features/professor_mode/presentation/story/professor_class_closed_page.dart';
import '../../features/professor_mode/presentation/actions/professor_add_student_page.dart';
import '../../features/professor_mode/presentation/actions/professor_convert_trial_page.dart';
import '../../features/professor_mode/presentation/actions/professor_enroll_page.dart';
import '../../features/professor_mode/presentation/actions/professor_makeup_page.dart';
import '../../features/professor_mode/presentation/actions/professor_new_lesson_page.dart';
import '../../features/professor_mode/presentation/actions/professor_notice_page.dart';
import '../../features/professor_mode/presentation/actions/professor_waitlist_page.dart';
import '../../features/professor_mode/presentation/professor_home_page.dart';
import '../../features/messages/presentation/conversation_page.dart';
import '../../features/messages/presentation/messages_inbox_page.dart';
import '../../features/messages/presentation/messaging_settings_pages.dart';
import '../../features/athlete/domain/agenda/class_agenda_entry.dart';
import '../../features/professor_mode/presentation/agenda/professor_agenda_lesson_page.dart';
import '../../features/professor_mode/presentation/agenda/professor_agenda_page.dart';
import '../../features/professor_mode/presentation/agenda/professor_agenda_session_page.dart';
import '../../features/professor_mode/presentation/agenda/professor_block_page.dart';
import '../../features/professor_mode/presentation/agenda/professor_calendar_sync_page.dart';
import '../../features/professor_mode/presentation/professor_classes_page.dart';
import '../../features/professor_mode/presentation/own_classes/professor_own_class_new_page.dart';
import '../../features/professor_mode/presentation/own_classes/professor_own_class_page.dart';
import '../../features/professor_mode/presentation/professor_more_page.dart';
import '../../features/professor_mode/presentation/professor_shell_page.dart';
import '../../features/professor_mode/presentation/professor_student_page.dart';
import '../../features/professor_mode/presentation/professor_student_profile_page.dart';
import '../../features/professor_mode/presentation/professor_students_page.dart';
import '../../features/professor_mode/presentation/earnings/professor_earnings_page.dart';
import '../../features/center_coach/presentation/center_coach_agenda_page.dart';
import '../../features/center_coach/presentation/center_coach_call_page.dart';
import '../../features/center_coach/presentation/center_coach_class_page.dart';
import '../../features/center_coach/presentation/center_coach_today_page.dart';
import '../../features/center_coach/presentation/center_coach_waitlist_page.dart';
import '../../features/center_coach/presentation/center_coach_leads_page.dart';
import '../../features/center_coach/presentation/center_coach_new_lead_page.dart';
import '../../features/center_coach/presentation/center_coach_trial_review_page.dart';
import '../../features/center_coach/presentation/center_coach_alerts_page.dart';
import '../../features/center_coach/presentation/center_coach_finance_page.dart';
import '../../features/center_coach/presentation/center_coach_invoice_page.dart';
import '../../features/center_coach/presentation/center_coach_student_page.dart';
import '../../features/center_coach/presentation/center_coach_students_page.dart';
import '../../features/center_coach/presentation/center_coach_checkin_page.dart';
import '../../features/center_coach/presentation/center_coach_classes_page.dart';
import '../../features/center_coach/presentation/center_mode_shell_page.dart';
import '../../features/center_coach/presentation/center_coach_new_student_page.dart';
import '../../features/center_coach/presentation/center_coach_team_page.dart';
import '../../features/center_coach/presentation/center_coach_messages_page.dart';
import '../../features/center_coach/presentation/center_coach_enroll_page.dart';
import '../../features/center_coach/presentation/center_coach_exit_requests_page.dart';
import '../../features/center_coach/presentation/center_coach_subscription_page.dart';
import '../../features/center_coach/presentation/center_coach_student_contracts_page.dart';
import '../../features/professor_mode/presentation/evaluations/athlete_evaluations_pages.dart';
import '../../features/professor_mode/presentation/evaluations/professor_evaluations_page.dart';
import '../../features/professor_mode/presentation/availability/athlete_private_lessons_pages.dart';
import '../../features/professor_mode/presentation/availability/professor_availability_page.dart';
import '../../features/professor_mode/presentation/earnings/professor_withdraw_page.dart';
import '../../features/professor_mode/presentation/earnings/professor_withdrawals_page.dart';
import '../../features/professor_mode/domain/professor_notices.dart'
    show ProfessorNoticePrefill;
import '../../features/professor_mode/presentation/notices/professor_arena_notice_page.dart';
import '../../features/professor_mode/presentation/notices/professor_notice_editor_page.dart';
import '../../features/professor_mode/presentation/notices/professor_notice_report_page.dart';
import '../../features/professor_mode/presentation/notices/professor_notice_student_page.dart';
import '../../features/professor_mode/presentation/notices/professor_notices_page.dart';
import '../../features/professor_mode/presentation/wallet/professor_payout_account_page.dart';
import '../../features/professor_mode/presentation/wallet/professor_student_invite_page.dart';
import '../../features/professor_mode/presentation/wallet/professor_wallet_add_student_page.dart';
import '../../features/professor_mode/domain/professor_wallet.dart'
    show ProfessorChargePrefill;
import '../../features/professor_mode/presentation/wallet/professor_wallet_charge_page.dart';
import '../../features/professor_mode/presentation/wallet/professor_wallet_page.dart';
import '../../features/professor_mode/presentation/wallet/professor_wallet_plans_page.dart';
import '../../features/professor_mode/presentation/wallet/professor_wallet_student_page.dart';
import '../../features/professor_links/presentation/professor_my_arenas_page.dart';
import '../../features/store/domain/store_checkout_models.dart';
import '../../features/store/presentation/store_address_page.dart';
import '../../features/store/presentation/store_cart_page.dart';
import '../../features/store/presentation/store_customize_page.dart';
import '../../features/store/presentation/store_favorites_page.dart';
import '../../features/store/presentation/store_order_page.dart';
import '../../features/store/presentation/store_order_review_page.dart';
import '../../features/store/presentation/store_orders_page.dart';
import '../../features/store/presentation/store_page.dart';
import '../../features/store/presentation/store_product_page.dart';
import '../../features/store/presentation/store_product_reviews_page.dart';
import '../../features/store/presentation/store_search_page.dart';
import '../../features/athlete/presentation/athlete_active_sessions_page.dart';
import '../../features/athlete/presentation/athlete_change_password_page.dart';
import '../../features/athlete/presentation/athlete_notification_settings_page.dart';
import '../../features/athlete/presentation/athlete_favorite_arenas_page.dart';
import '../../features/athlete/presentation/athlete_notifications_page.dart';
import '../../features/arenas/domain/arena_search_filters.dart';
import '../../features/athlete/presentation/athlete_match_detail_page.dart';
import '../../features/athlete/presentation/athlete_match_play_by_play_page.dart';
import '../../features/athlete/presentation/athlete_quest_page.dart';
import '../../features/athlete/presentation/sand_rank/sand_rank_track_page.dart';
import '../../features/athlete/domain/how_it_works/how_it_works_rules.dart';
import '../../features/athlete/presentation/how_it_works/how_it_works_page.dart';
import '../../features/athlete/presentation/athlete_match_history_page.dart';
import '../../features/athlete/presentation/athlete_tournament_detail_page.dart';
import '../../features/athlete/presentation/athlete_privacy_security_page.dart';
import '../../features/athlete/presentation/athlete_sports_levels_page.dart';
import '../../features/athlete/presentation/athlete_profile_update_success_page.dart';
import '../../features/athlete/presentation/arena_reviews_page.dart';
import '../../features/athlete/presentation/athlete_community_page.dart';
import '../../features/athlete/presentation/athlete_shell_page.dart';
import '../../features/tournaments/presentation/league_detail_page.dart';
import '../../features/athlete/presentation/athlete_discover_page.dart';
import '../../features/tournaments/presentation/team_discover_page.dart';
import '../../features/tournaments/presentation/team_profile/team_public_profile_page.dart';
import '../../features/organizer_public_profile/presentation/organizer_public_profile_page.dart';
import '../../features/organizer_public_profile/presentation/organizers_directory_page.dart';
import '../../features/class_directory/domain/class_directory.dart';
import '../../features/class_directory/presentation/class_directory_page.dart';
import '../../features/class_directory/presentation/class_provider_detail_page.dart';
import '../../features/organizer/presentation/public_profile/organizer_own_public_profile_page.dart';
import '../../features/organizer/presentation/public_profile/organizer_public_profile_editor_page.dart';
import '../../features/ranking/domain/ranking_story.dart';
import '../../features/ranking/presentation/athlete_ranking_page.dart';
import '../../features/tournaments/presentation/my_tournaments_page.dart';
import '../../features/tournaments/presentation/tournament_discovery_list_page.dart';
import '../../features/tournaments/presentation/double_elimination_bracket_page.dart';
import '../../features/tournaments/presentation/tournament_detail_page.dart';
import '../../features/tournaments/presentation/tournament_categories_page.dart';
import '../../features/tournaments/presentation/tournament_category_view_page.dart';
import '../../features/tournaments/presentation/tournament_group_view_page.dart';
import '../../features/tournaments/presentation/registration_credential/registration_credential_page.dart';
import '../../features/tournaments/presentation/focus/focus_section.dart';
import '../../features/tournaments/presentation/focus/focus_shell_page.dart';
import '../../features/tournaments/presentation/tournament_bracket_page.dart';
import '../../features/tournaments/presentation/tournament_groups_page.dart';
import '../../features/tournaments/presentation/tournament_podium_page.dart';
import '../../features/tournaments/presentation/tournament_review_page.dart';
import '../../features/tournaments/presentation/tournament_enrolled_album_page.dart';
import '../../features/tournaments/presentation/tournament_prizes_page.dart';
import '../../features/tournaments/presentation/tournament_predictions_page.dart';
import '../../features/prize_draw/presentation/prize_draw_page.dart';
import '../../features/tournament_voting/presentation/tournament_voting_page.dart';
import '../../features/tournament_voting/presentation/share/voting_share_card_page.dart';
import '../../features/prize_draw/presentation/prize_requirements_page.dart';
import '../../features/prize_draw/presentation/prize_story_page.dart';
import '../../features/tournaments/presentation/tournament_external_invite_page.dart';
import '../../features/tournaments/presentation/tournament_partner_invite_page.dart';
import '../../features/tournaments/domain/registration_wizard_step.dart';
import '../../features/tournaments/domain/registration_payment_method.dart';
import '../../features/tournaments/domain/tournament_registration_pix_args.dart';
import '../../features/tournaments/domain/tournament_registration_success_args.dart';
import '../../features/tournaments/presentation/registration_wizard/registration_category_page.dart';
import '../../features/tournaments/presentation/registration_wizard/registration_consent_page.dart';
import '../../features/tournaments/presentation/registration_wizard/registration_gate_page.dart';
import '../../features/tournaments/presentation/registration_wizard/registration_partner_page.dart';
import '../../features/tournaments/presentation/registration_wizard/registration_terms_page.dart';
import '../../features/tournaments/presentation/registration_wizard/registration_uniform_page.dart';
import '../../features/tournaments/presentation/registration_wizard/registration_waiting_page.dart';
import '../../features/tournaments/presentation/tournament_registration_payment_page.dart';
import '../../features/tournaments/presentation/tournament_registration_pix_page.dart';
import '../../features/tournaments/presentation/tournament_registration_success_page.dart';
import '../../features/tournaments/presentation/tournament_substitution_status_page.dart';
import '../../features/tournaments/presentation/tournament_substitution_wizard_page.dart';
import '../auth/post_login_destination.dart';
import '../auth/auth_providers.dart';
import '../deep_link/app_deep_link_logic.dart';
import '../deep_link/deep_link_providers.dart';
import 'go_router_refresh.dart';
import 'routes.dart';

bool _routeIsRegister(GoRouterState state) {
  return routeIsRegisterPath(state.uri.path, state.matchedLocation);
}

Future<String?> _resolveAuthenticatedRedirect({
  required Ref ref,
  required User user,
  required IdTokenResult token,
  required GoRouterState state,
  required bool leavingAuthRoute,
}) {
  return resolveAuthenticatedRedirect(
    ref: ref,
    user: user,
    token: token,
    path: state.uri.path,
    matchedLocation: state.matchedLocation,
    leavingAuthRoute: leavingAuthRoute,
  );
}

/// Router centralizado com guard baseado em [authProvider].
final goRouterProvider = Provider<GoRouter>((ref) {
  ref.keepAlive();
  final refresh = ref.watch(goRouterRefreshNotifierProvider);

  return GoRouter(
    initialLocation: AppRoutes.discover,
    observers: [NexaPopupRouteObserver()],
    refreshListenable: refresh,
    redirect: (context, state) async {
      final authAsync = ref.read(authProvider);

      // Link externo que o próprio Flutter entregou cru (`nexago://loja/…`,
      // Universal/App Link): traduz pelo mesmo mapa do `app_links` antes de
      // qualquer guarda — senão o host vira parte do nada e cai no "Page Not
      // Found". Ver `externalDeepLinkLocation`.
      final deepLink = externalDeepLinkLocation(
        state.uri,
        fallback: AppRoutes.discover,
      );
      if (deepLink != null) {
        switch (deepLinkLanding(
          path: deepLink,
          authLoading: authAsync.isLoading,
          signedIn: authAsync.valueOrNull != null,
          bootstrapPending: isSessionBootstrapPending(ref),
        )) {
          case DeepLinkLanding.direct:
            return deepLink;
          case DeepLinkLanding.afterLoading:
            ref.read(pendingDeepLinkPathProvider.notifier).state = deepLink;
            return AppRoutes.authLoading;
          case DeepLinkLanding.afterLogin:
            ref.read(pendingDeepLinkPathProvider.notifier).state = deepLink;
            return AppRoutes.login;
        }
      }

      final path = state.uri.path;
      final isAuthRoute = path == AppRoutes.login ||
          path == AppRoutes.register ||
          path == AppRoutes.forgotPassword;
      final isPublicRoute = path.startsWith('/convite/');

      if (authAsync.isLoading) {
        // Abertura do app, com a sessão ainda sendo lida do aparelho: a
        // tela de carregamento entra já, em vez de a Início aparecer antes.
        final opening = !authAsync.hasValue &&
            !isAuthRoute &&
            !isPublicRoute &&
            path != AppRoutes.authLoading;
        if (!opening) return null;
        if (path != AppRoutes.discover) {
          ref.read(pendingDeepLinkPathProvider.notifier).state =
              state.uri.toString();
        }
        return AppRoutes.authLoading;
      }
      if (authAsync.hasError) {
        return AppRoutes.login;
      }

      final user = authAsync.valueOrNull;
      if (user == null && path == AppRoutes.authLoading) {
        return AppRoutes.login;
      }

      if (user == null && !isAuthRoute && !isPublicRoute) {
        return AppRoutes.login;
      }

      if (user != null && isAuthRoute) {
        if (_routeIsRegister(state)) {
          return null;
        }
        final token = await _safeGetIdTokenResult(ref, user);
        if (token == null) {
          return AppRoutes.login;
        }
        return _resolveAuthenticatedRedirect(
          ref: ref,
          user: user,
          token: token,
          state: state,
          leavingAuthRoute: true,
        );
      }

      if (user != null) {
        final token = await _safeGetIdTokenResult(ref, user);
        if (token == null) {
          return isAuthRoute ? null : AppRoutes.login;
        }
        return _resolveAuthenticatedRedirect(
          ref: ref,
          user: user,
          token: token,
          state: state,
          leavingAuthRoute: false,
        );
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        name: AppRouteNames.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.register,
        name: AppRouteNames.register,
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        name: AppRouteNames.forgotPassword,
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: AppRoutes.authLoading,
        name: AppRouteNames.authLoading,
        builder: (context, state) => const AuthLoadingPage(),
      ),
      GoRoute(
        path: AppRoutes.roleSelection,
        name: AppRouteNames.roleSelection,
        builder: (context, state) => const RoleSelectionPage(),
      ),
      // Modo Professor: Hoje · Agenda · Alunos · Mensagens · Mais (a ordem dos branches é a da
      // barra). Aluno e Turmas empilham sem a barra.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ProfessorShellPage(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.professorHome,
                name: AppRouteNames.professorHome,
                builder: (context, state) => const ProfessorHomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.professorAgenda,
                name: AppRouteNames.professorAgenda,
                builder: (context, state) => const ProfessorAgendaPage(),
                routes: [
                  GoRoute(
                    path: 'aula/:sessionId',
                    name: AppRouteNames.professorAgendaSession,
                    builder: (context, state) => ProfessorAgendaSessionPage(
                      sessionId:
                          state.pathParameters['sessionId']?.trim() ?? '',
                      entry: state.extra is ClassAgendaEntry
                          ? state.extra! as ClassAgendaEntry
                          : null,
                    ),
                  ),
                  GoRoute(
                    path: 'particular/:bookingId',
                    name: AppRouteNames.professorAgendaLesson,
                    builder: (context, state) => ProfessorAgendaLessonPage(
                      bookingId:
                          state.pathParameters['bookingId']?.trim() ?? '',
                    ),
                  ),
                  GoRoute(
                    path: 'bloqueio',
                    name: AppRouteNames.professorBlockNew,
                    builder: (context, state) => const ProfessorBlockPage(),
                    routes: [
                      GoRoute(
                        path: ':blockId',
                        name: AppRouteNames.professorBlockEdit,
                        builder: (context, state) => ProfessorBlockPage(
                          blockId:
                              state.pathParameters['blockId']?.trim() ?? '',
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'sincronizar',
                    name: AppRouteNames.professorCalendarSync,
                    builder: (context, state) =>
                        const ProfessorCalendarSyncPage(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.professorStudents,
                name: AppRouteNames.professorStudents,
                builder: (context, state) => const ProfessorStudentsPage(),
                routes: [
                  GoRoute(
                    path: ':arenaId/:studentId',
                    name: AppRouteNames.professorStudent,
                    builder: (context, state) => ProfessorStudentPage(
                      arenaId: state.pathParameters['arenaId']?.trim() ?? '',
                      studentId:
                          state.pathParameters['studentId']?.trim() ?? '',
                    ),
                    routes: [
                      GoRoute(
                        path: 'perfil/:athleteId',
                        name: AppRouteNames.professorStudentProfile,
                        builder: (context, state) =>
                            ProfessorStudentProfilePage(
                          athleteId:
                              state.pathParameters['athleteId']?.trim() ?? '',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.professorMessages,
                name: AppRouteNames.professorMessages,
                builder: (context, state) =>
                    const MessagesInboxPage(professorMode: true),
                routes: [
                  // Literais antes de `:conversationId`.
                  GoRoute(
                    path: 'respostas-rapidas',
                    name: AppRouteNames.professorMessageTemplates,
                    builder: (context, state) => const MessageTemplatesPage(),
                  ),
                  GoRoute(
                    path: 'atendimento',
                    name: AppRouteNames.professorServiceHours,
                    builder: (context, state) => const ServiceHoursPage(),
                  ),
                  GoRoute(
                    path: ':conversationId',
                    name: AppRouteNames.professorConversation,
                    builder: (context, state) => ConversationPage(
                      conversationId:
                          state.pathParameters['conversationId']?.trim() ?? '',
                      professorMode: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.professorMore,
                name: AppRouteNames.professorMore,
                builder: (context, state) => const ProfessorMorePage(),
                routes: [
                  GoRoute(
                    path: 'turmas',
                    name: AppRouteNames.professorClasses,
                    builder: (context, state) => const ProfessorClassesPage(),
                    routes: [
                      // Turma própria do independente (B10).
                      GoRoute(
                        path: 'nova-propria',
                        name: AppRouteNames.professorOwnClassNew,
                        builder: (context, state) => ProfessorOwnClassNewPage(
                          arenaId: state.uri.queryParameters['arenaId'],
                        ),
                      ),
                      GoRoute(
                        path: 'propria/:classId',
                        name: AppRouteNames.professorOwnClass,
                        builder: (context, state) => ProfessorOwnClassPage(
                          classId:
                              state.pathParameters['classId']?.trim() ?? '',
                        ),
                      ),
                    ],
                  ),
                  // Comunicados do professor (F1–F5).
                  GoRoute(
                    path: 'comunicados',
                    name: AppRouteNames.professorNotices,
                    builder: (context, state) => const ProfessorNoticesPage(),
                    routes: [
                      GoRoute(
                        path: 'novo',
                        name: AppRouteNames.professorNoticeNew,
                        // Repassar o comunicado da arena (F6) chega
                        // preenchido pelo `extra`.
                        builder: (context, state) => ProfessorNoticeEditorPage(
                          prefill: state.extra is ProfessorNoticePrefill
                              ? state.extra! as ProfessorNoticePrefill
                              : null,
                        ),
                      ),
                      // F6: comunicado da gestão da arena (literal antes de
                      // `:noticeId`).
                      GoRoute(
                        path: 'arena/:noticeId',
                        name: AppRouteNames.professorArenaNotice,
                        builder: (context, state) => ProfessorArenaNoticePage(
                          noticeId:
                              state.pathParameters['noticeId']?.trim() ?? '',
                        ),
                      ),
                      GoRoute(
                        path: ':noticeId',
                        name: AppRouteNames.professorNoticeReport,
                        builder: (context, state) => ProfessorNoticeReportPage(
                          noticeId:
                              state.pathParameters['noticeId']?.trim() ?? '',
                        ),
                        routes: [
                          GoRoute(
                            path: 'editar',
                            name: AppRouteNames.professorNoticeEdit,
                            builder: (context, state) =>
                                ProfessorNoticeEditorPage(
                              noticeId:
                                  state.pathParameters['noticeId']?.trim(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  // Plano de aula (H1–H5).
                  GoRoute(
                    path: 'planos-de-aula',
                    name: AppRouteNames.professorLessonPlans,
                    builder: (context, state) =>
                        const ProfessorLessonPlansPage(),
                    routes: [
                      GoRoute(
                        path: 'editar',
                        name: AppRouteNames.professorLessonPlanEditor,
                        builder: (context, state) {
                          final kind = LessonPlanKind.parse(
                                state.uri.queryParameters['kind'],
                              ) ??
                              LessonPlanKind.session;
                          return ProfessorLessonPlanEditorPage(
                            kind: kind,
                            refId:
                                state.uri.queryParameters['refId']?.trim() ??
                                    '',
                            prefill: state.extra is LessonPlanContent
                                ? state.extra! as LessonPlanContent
                                : null,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'aula',
                        name: AppRouteNames.professorLessonLive,
                        builder: (context, state) => ProfessorLessonLivePage(
                          planId:
                              state.uri.queryParameters['planId']?.trim() ?? '',
                        ),
                      ),
                      GoRoute(
                        path: 'registro',
                        name: AppRouteNames.professorLessonReview,
                        builder: (context, state) => ProfessorLessonReviewPage(
                          planId:
                              state.uri.queryParameters['planId']?.trim() ?? '',
                        ),
                      ),
                    ],
                  ),
                  // Fase 10: disponibilidade para particulares (A10).
                  GoRoute(
                    path: 'disponibilidade',
                    name: AppRouteNames.professorAvailability,
                    builder: (context, state) =>
                        const ProfessorAvailabilityPage(),
                  ),
                  // Fase 8: avaliação dos alunos.
                  GoRoute(
                    path: 'avaliacoes',
                    name: AppRouteNames.professorEvaluations,
                    builder: (context, state) =>
                        const ProfessorEvaluationsPage(),
                    routes: [
                      GoRoute(
                        path: ':athleteId',
                        name: AppRouteNames.professorEvaluate,
                        builder: (context, state) => ProfessorEvaluatePage(
                          athleteId:
                              state.pathParameters['athleteId']?.trim() ?? '',
                          period: state.uri.queryParameters['period'],
                        ),
                      ),
                    ],
                  ),
                  // Fase 6: ganhos do repasse (equipe) e saque por PIX.
                  GoRoute(
                    path: 'ganhos',
                    name: AppRouteNames.professorEarnings,
                    builder: (context, state) => const ProfessorEarningsPage(),
                    routes: [
                      GoRoute(
                        path: 'sacar',
                        name: AppRouteNames.professorWithdraw,
                        builder: (context, state) =>
                            const ProfessorWithdrawPage(),
                      ),
                      GoRoute(
                        path: 'chave-pix',
                        name: AppRouteNames.professorPixKey,
                        builder: (context, state) =>
                            const ProfessorPixKeyPage(),
                      ),
                      GoRoute(
                        path: 'saques',
                        name: AppRouteNames.professorWithdrawals,
                        builder: (context, state) =>
                            const ProfessorWithdrawalsPage(),
                      ),
                    ],
                  ),
                  // Fase 3: carteira do professor independente.
                  GoRoute(
                    path: 'conta',
                    name: AppRouteNames.professorPayoutAccount,
                    builder: (context, state) =>
                        const ProfessorPayoutAccountPage(),
                  ),
                  GoRoute(
                    path: 'planos',
                    name: AppRouteNames.professorWalletPlans,
                    builder: (context, state) =>
                        const ProfessorWalletPlansPage(),
                  ),
                  GoRoute(
                    path: 'carteira',
                    name: AppRouteNames.professorWallet,
                    builder: (context, state) => const ProfessorWalletPage(),
                    routes: [
                      GoRoute(
                        path: 'adicionar',
                        name: AppRouteNames.professorWalletAddStudent,
                        builder: (context, state) =>
                            const ProfessorWalletAddStudentPage(),
                      ),
                      GoRoute(
                        path: 'aluno/:athleteId',
                        name: AppRouteNames.professorWalletStudent,
                        builder: (context, state) => ProfessorWalletStudentPage(
                          athleteId:
                              state.pathParameters['athleteId']?.trim() ?? '',
                        ),
                        routes: [
                          GoRoute(
                            path: 'perfil',
                            name: AppRouteNames.professorWalletStudentProfile,
                            builder: (context, state) =>
                                ProfessorStudentProfilePage(
                              athleteId:
                                  state.pathParameters['athleteId']?.trim() ??
                                      '',
                            ),
                          ),
                          GoRoute(
                            path: 'cobrar',
                            name: AppRouteNames.professorWalletCharge,
                            builder: (context, state) =>
                                ProfessorWalletChargePage(
                              athleteId:
                                  state.pathParameters['athleteId']?.trim() ??
                                      '',
                              // Mensalidade da turma própria chega
                              // preenchida pelo `extra`.
                              prefill: state.extra is ProfessorChargePrefill
                                  ? state.extra! as ProfessorChargePrefill
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      // Fase 2 do modo Professor: ações nas Aulas da arena, sem a barra.
      GoRoute(
        path: AppRoutes.professorAddStudent,
        name: AppRouteNames.professorAddStudent,
        builder: (context, state) => ProfessorAddStudentPage(
          arenaId: _queryOrNull(state, 'arenaId'),
        ),
      ),
      GoRoute(
        path: AppRoutes.professorEnroll,
        name: AppRouteNames.professorEnroll,
        builder: (context, state) => ProfessorEnrollPage(
          arenaId: state.pathParameters['arenaId']?.trim() ?? '',
          studentName: _queryOrNull(state, 'name') ?? 'Aluno',
          athleteId: _queryOrNull(state, 'athleteId'),
          studentId: _queryOrNull(state, 'studentId'),
          classId: _queryOrNull(state, 'classId'),
          waitlistEntryId: _queryOrNull(state, 'entryId'),
        ),
      ),
      GoRoute(
        path: AppRoutes.professorConvertTrial,
        name: AppRouteNames.professorConvertTrial,
        builder: (context, state) => ProfessorConvertTrialPage(
          arenaId: state.pathParameters['arenaId']?.trim() ?? '',
          athleteId: _queryOrNull(state, 'athleteId') ?? '',
          name: _queryOrNull(state, 'name') ?? 'Aluno',
          classId: _queryOrNull(state, 'classId'),
          date: _queryOrNull(state, 'date'),
        ),
      ),
      GoRoute(
        path: AppRoutes.professorNewLesson,
        name: AppRouteNames.professorNewLesson,
        builder: (context, state) => ProfessorNewLessonPage(
          arenaId: state.pathParameters['arenaId']?.trim() ?? '',
          studentId: _queryOrNull(state, 'studentId'),
        ),
      ),
      GoRoute(
        path: AppRoutes.professorMakeup,
        name: AppRouteNames.professorMakeup,
        builder: (context, state) => ProfessorMakeupPage(
          arenaId: state.pathParameters['arenaId']?.trim() ?? '',
          studentId: state.pathParameters['studentId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.professorWaitlist,
        name: AppRouteNames.professorWaitlist,
        builder: (context, state) => ProfessorWaitlistPage(
          arenaId: state.pathParameters['arenaId']?.trim() ?? '',
          classId: state.pathParameters['classId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.professorNotice,
        name: AppRouteNames.professorNotice,
        builder: (context, state) => ProfessorNoticePage(
          arenaId: state.pathParameters['arenaId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.organizerHome,
        name: AppRouteNames.organizerHome,
        builder: (context, state) => const OrganizerHomePage(),
        routes: [
          GoRoute(
            path: 'wallet',
            name: AppRouteNames.organizerWallet,
            builder: (context, state) => const OrganizerFinancialPage(),
          ),
          GoRoute(
            path: 'perfil-publico',
            name: AppRouteNames.organizerPublicProfileEdit,
            builder: (context, state) =>
                const OrganizerPublicProfileEditorPage(),
            routes: [
              GoRoute(
                path: 'visualizar',
                name: AppRouteNames.organizerPublicProfilePreview,
                builder: (context, state) =>
                    const OrganizerOwnPublicProfilePage(),
              ),
            ],
          ),
          GoRoute(
            path: 'create',
            name: AppRouteNames.organizerCreate,
            builder: (context, state) => const OrganizerCreateChooserPage(),
          ),
          GoRoute(
            path: 'tournaments/new/express',
            name: AppRouteNames.organizerTournamentCreateExpress,
            builder: (context, state) => const TournamentExpressCreatePage(),
          ),
          GoRoute(
            path: 'tournaments/new/identity',
            name: AppRouteNames.organizerTournamentCreateIdentity,
            builder: (context, state) => const TournamentCreateIdentityPage(),
          ),
          GoRoute(
            path: 'tournaments/new/location',
            name: AppRouteNames.organizerTournamentCreateLocation,
            builder: (context, state) => const TournamentCreateLocationPage(),
          ),
          GoRoute(
            path: 'tournaments/new/categories',
            name: AppRouteNames.organizerTournamentCreateCategories,
            builder: (context, state) => const TournamentCreateCategoriesPage(),
          ),
          GoRoute(
            path: 'tournaments/new/format',
            name: AppRouteNames.organizerTournamentCreateFormat,
            redirect: (context, state) =>
                state.namedLocation(AppRouteNames.organizerTournamentCreateCategories),
          ),
          GoRoute(
            path: 'tournaments/new/registration',
            name: AppRouteNames.organizerTournamentCreateRegistration,
            builder: (context, state) =>
                const TournamentCreateRegistrationPage(),
          ),
          GoRoute(
            path: 'tournaments/new/prizes',
            name: AppRouteNames.organizerTournamentCreatePrizes,
            builder: (context, state) => const TournamentCreatePrizesPage(),
          ),
          GoRoute(
            path: 'tournaments/new/rules',
            name: AppRouteNames.organizerTournamentCreateRules,
            builder: (context, state) => const TournamentCreateRulesPage(),
          ),
          GoRoute(
            path: 'tournaments/new/review',
            name: AppRouteNames.organizerTournamentCreateReview,
            builder: (context, state) => const TournamentCreateReviewPage(),
          ),
          GoRoute(
            path: 'tournaments/published',
            name: AppRouteNames.organizerTournamentPublished,
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! TournamentPublishedArgs) {
                return const Scaffold(
                  body: Center(child: Text('Dados do torneio inválidos.')),
                );
              }
              return TournamentPublishedPage(args: extra);
            },
          ),
          GoRoute(
            path: 'leagues/new/identity',
            name: AppRouteNames.organizerLeagueCreateIdentity,
            builder: (context, state) => const LeagueCreateIdentityPage(),
          ),
          GoRoute(
            path: 'leagues/new/season',
            name: AppRouteNames.organizerLeagueCreateSeason,
            builder: (context, state) => const LeagueCreateSeasonPage(),
          ),
          GoRoute(
            path: 'leagues/new/categories',
            name: AppRouteNames.organizerLeagueCreateCategories,
            builder: (context, state) => const LeagueCreateCategoriesPage(),
          ),
          GoRoute(
            path: 'leagues/new/ranking',
            name: AppRouteNames.organizerLeagueCreateRanking,
            builder: (context, state) => const LeagueCreateRankingPage(),
          ),
          GoRoute(
            path: 'leagues/new/stages',
            name: AppRouteNames.organizerLeagueCreateStages,
            builder: (context, state) => const LeagueCreateStagesPage(),
          ),
          GoRoute(
            path: 'leagues/new/review',
            name: AppRouteNames.organizerLeagueCreateReview,
            builder: (context, state) => const LeagueCreateReviewPage(),
          ),
          GoRoute(
            path: 'leagues/published',
            name: AppRouteNames.organizerLeaguePublished,
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! LeaguePublishedArgs) {
                return const Scaffold(
                  body: Center(child: Text('Dados da liga inválidos.')),
                );
              }
              return LeaguePublishedPage(args: extra);
            },
          ),
          GoRoute(
            path: 'leagues/:leagueId/stages/new/location',
            name: AppRouteNames.organizerLeagueStageCreateLocation,
            builder: (context, state) =>
                const LeagueStageCreateLocationPage(),
          ),
          GoRoute(
            path: 'leagues/:leagueId/stages/new/categories',
            name: AppRouteNames.organizerLeagueStageCreateCategories,
            builder: (context, state) =>
                const LeagueStageCreateCategoriesPage(),
          ),
          GoRoute(
            path: 'leagues/:leagueId/stages/new/review',
            name: AppRouteNames.organizerLeagueStageCreateReview,
            builder: (context, state) => const LeagueStageCreateReviewPage(),
          ),
          GoRoute(
            path: 'leagues/:leagueId/stages/published',
            name: AppRouteNames.organizerLeagueStagePublished,
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! LeagueStagePublishedArgs) {
                return const Scaffold(
                  body: Center(child: Text('Dados da etapa inválidos.')),
                );
              }
              return LeagueStagePublishedPage(args: extra);
            },
          ),
          GoRoute(
            path: 'tournaments/:tournamentId',
            name: AppRouteNames.organizerTournamentDetail,
            builder: (context, state) {
              final tournamentId =
                  state.pathParameters['tournamentId']?.trim() ?? '';
              return OrganizerTournamentDetailPage(tournamentId: tournamentId);
            },
            routes: [
              GoRoute(
                path: 'matches',
                name: AppRouteNames.organizerMatchCenter,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  final categoryId =
                      state.uri.queryParameters['categoryId']?.trim() ?? '';
                  return OrganizerMatchCenterPage(
                    tournamentId: tournamentId,
                    initialCategoryId: categoryId,
                  );
                },
                routes: [
                  GoRoute(
                    path: 'queue',
                    name: AppRouteNames.organizerMatchQueue,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      return OrganizerMatchCallQueuePage(
                        tournamentId: tournamentId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'courts',
                    name: AppRouteNames.organizerMatchCourts,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      return OrganizerCourtPanelPage(
                        tournamentId: tournamentId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'schedule',
                    name: AppRouteNames.organizerMatchSchedule,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      return OrganizerCourtScheduleGridPage(
                        tournamentId: tournamentId,
                      );
                    },
                    routes: [
                      GoRoute(
                        path: 'pick',
                        name: AppRouteNames.organizerMatchSchedulePick,
                        builder: (context, state) {
                          final tournamentId =
                              state.pathParameters['tournamentId']?.trim() ??
                                  '';
                          return OrganizerSchedulePickPage(
                            tournamentId: tournamentId,
                          );
                        },
                        routes: [
                          GoRoute(
                            path: ':matchId/time',
                            name: AppRouteNames.organizerMatchScheduleTime,
                            builder: (context, state) {
                              final tournamentId =
                                  state.pathParameters['tournamentId']
                                          ?.trim() ??
                                      '';
                              final matchId =
                                  state.pathParameters['matchId']?.trim() ?? '';
                              return OrganizerScheduleTimePage(
                                tournamentId: tournamentId,
                                matchId: matchId,
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'auto-schedule',
                    name: AppRouteNames.organizerMatchAutoSchedule,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      return OrganizerAutoSchedulePage(
                        tournamentId: tournamentId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'insights',
                    name: AppRouteNames.organizerMatchInsights,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      return OrganizerMatchInsightsPage(
                        tournamentId: tournamentId,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':matchId/check-in',
                    name: AppRouteNames.organizerMatchCheckIn,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final matchId =
                          state.pathParameters['matchId']?.trim() ?? '';
                      return OrganizerMatchCheckInPage(
                        tournamentId: tournamentId,
                        matchId: matchId,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':matchId/live',
                    name: AppRouteNames.organizerMatchLive,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final matchId =
                          state.pathParameters['matchId']?.trim() ?? '';
                      return OrganizerMatchLiveTablePage(
                        tournamentId: tournamentId,
                        matchId: matchId,
                      );
                    },
                  ),
                  GoRoute(
                    // Mesa da rodada King of the Court: elenco, fila e tabela —
                    // a tela de sets não serve a uma rodada sem dois lados.
                    path: ':matchId/koc',
                    name: AppRouteNames.organizerKocTable,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final matchId =
                          state.pathParameters['matchId']?.trim() ?? '';
                      final categoryId =
                          state.uri.queryParameters['categoryId']?.trim() ?? '';
                      return OrganizerKocTablePage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                        matchId: matchId,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':matchId/quick-score',
                    name: AppRouteNames.organizerMatchQuickScore,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final matchId =
                          state.pathParameters['matchId']?.trim() ?? '';
                      return OrganizerMatchQuickScorePage(
                        tournamentId: tournamentId,
                        matchId: matchId,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':matchId/validate',
                    name: AppRouteNames.organizerMatchValidate,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final matchId =
                          state.pathParameters['matchId']?.trim() ?? '';
                      return OrganizerMatchValidatePage(
                        tournamentId: tournamentId,
                        matchId: matchId,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':matchId/summary',
                    name: AppRouteNames.organizerMatchSummary,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final matchId =
                          state.pathParameters['matchId']?.trim() ?? '';
                      return OrganizerMatchSummaryPage(
                        tournamentId: tournamentId,
                        matchId: matchId,
                      );
                    },
                  ),
                ],
              ),
              GoRoute(
                path: 'uniforms',
                name: AppRouteNames.organizerTournamentUniforms,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  final categoryId =
                      state.uri.queryParameters['categoryId']?.trim();
                  return OrganizerTournamentUniformsPage(
                    tournamentId: tournamentId,
                    initialCategoryId:
                        categoryId != null && categoryId.isNotEmpty
                        ? categoryId
                        : null,
                  );
                },
              ),
              GoRoute(
                path: 'categories',
                name: AppRouteNames.organizerTournamentCategories,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  return OrganizerTournamentCategoriesPage(
                    tournamentId: tournamentId,
                  );
                },
              ),
              GoRoute(
                path: 'overview',
                name: AppRouteNames.organizerTournamentOverview,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  return OrganizerTournamentOverviewPage(
                    tournamentId: tournamentId,
                  );
                },
              ),
              GoRoute(
                path: 'financial',
                name: AppRouteNames.organizerTournamentFinancial,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  return OrganizerTournamentFinancialPage(
                    tournamentId: tournamentId,
                  );
                },
              ),
              GoRoute(
                path: 'operations',
                name: AppRouteNames.organizerTournamentOperations,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  return OrganizerTournamentOperationsPage(
                    tournamentId: tournamentId,
                  );
                },
              ),
              GoRoute(
                path: 'staff',
                name: AppRouteNames.organizerTournamentStaff,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  return OrganizerTournamentStaffPage(
                    tournamentId: tournamentId,
                  );
                },
              ),
              GoRoute(
                path: 'announce',
                name: AppRouteNames.organizerTournamentAnnounce,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  return OrganizerTournamentAnnouncePage(
                    tournamentId: tournamentId,
                  );
                },
              ),
              GoRoute(
                path: 'reviews',
                name: AppRouteNames.organizerTournamentReviews,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  return OrganizerTournamentReviewsPage(
                    tournamentId: tournamentId,
                  );
                },
              ),
              GoRoute(
                path: 'stories/:shareId',
                name: AppRouteNames.organizerTournamentStories,
                builder: (context, state) {
                  final shareId =
                      state.pathParameters['shareId']?.trim() ?? '';
                  return OrganizerStorySharePage(shareId: shareId);
                },
              ),
              GoRoute(
                path: 'categories/:categoryId',
                name: AppRouteNames.organizerCategoryShell,
                builder: (context, state) {
                  final tournamentId =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  final categoryId =
                      state.pathParameters['categoryId']?.trim() ?? '';
                  return OrganizerCategoryShellPage(
                    tournamentId: tournamentId,
                    categoryId: categoryId,
                  );
                },
                routes: [
                  GoRoute(
                    path: 'teams',
                    name: AppRouteNames.organizerCategoryTeams,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      return OrganizerCategoryTeamsPage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'payments',
                    name: AppRouteNames.organizerCategoryPayments,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      return OrganizerCategoryPaymentsPage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'seeding',
                    name: AppRouteNames.organizerCategorySeeding,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      return OrganizerCategorySeedingPage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'generate-bracket',
                    name: AppRouteNames.organizerCategoryGenerateBracket,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      final format =
                          state.uri.queryParameters['format']?.trim() ??
                              'groups_knockout';
                      return OrganizerCategoryGenerateBracketPage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                        format: format,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'format',
                    name: AppRouteNames.organizerCategoryFormat,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      return OrganizerCategoryFormatPage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'communicate',
                    name: AppRouteNames.organizerCategoryCommunicate,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      return OrganizerCategoryCommunicatePage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'bracket',
                    name: AppRouteNames.organizerCategoryBracket,
                    builder: (context, state) {
                      final tournamentId =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      final tab =
                          state.uri.queryParameters['tab']?.trim() ?? 'winners';
                      return OrganizerCategoryBracketPage(
                        tournamentId: tournamentId,
                        categoryId: categoryId,
                        initialTab: tab,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.home,
        redirect: (context, state) => AppRoutes.discover,
      ),
      GoRoute(
        path: AppRoutes.discover,
        name: AppRouteNames.discover,
        redirect: (context, state) {
          final tab = state.uri.queryParameters['tab']?.trim().toLowerCase();
          if (tab == 'profile' || tab == 'perfil') {
            return AppRoutes.athleteProfile;
          }
          // A 5ª aba pode ser a Loja (flag): a Comunidade tem endereço próprio.
          if (tab == 'comunidade' || tab == 'community') {
            return AppRoutes.community;
          }
          return null;
        },
        builder: (context, state) {
          final tab = state.uri.queryParameters['tab']?.trim().toLowerCase();
          final initialIndex = switch (tab) {
            'agenda' => 1,
            'jogar' || 'reservar' => 2,
            'torneios' || 'competir' || 'feed' => 3,
            _ => 0,
          };
          // `reservar` é o endereço antigo da aba: abre direto no mapa.
          return AthleteShellPage(
            initialIndex: initialIndex,
            openCourts: tab == 'reservar',
          );
        },
      ),
      // Minhas reservas deixou de existir: a Agenda faz o mesmo. O caminho fica
      // porque pushes (`url: /my-bookings`), banners e links antigos ainda o usam.
      GoRoute(
        path: AppRoutes.myBookings,
        name: AppRouteNames.myBookings,
        redirect: (context, state) {
          selectAthleteShellAgendaTab(context);
          return '${AppRoutes.discover}?tab=agenda';
        },
      ),
      GoRoute(
        path: AppRoutes.favoriteArenas,
        name: AppRouteNames.favoriteArenas,
        builder: (context, state) {
          final extra = state.extra;
          return AthleteFavoriteArenasPage(
            slotFilters: extra is ArenaSearchSlotFilters ? extra : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.athleteProfile,
        name: AppRouteNames.athleteProfile,
        builder: (context, state) {
          final viewed = state.uri.queryParameters['userId']?.trim();
          return AthleteProfilePage(
            viewedUserId: viewed != null && viewed.isNotEmpty ? viewed : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.athleteProfileEdit,
        name: AppRouteNames.athleteProfileEdit,
        builder: (context, state) {
          final focus = state.uri.queryParameters['focus'];
          return AthleteEditProfilePage(initialFocus: focus);
        },
      ),
      GoRoute(
        path: AppRoutes.athleteCompleteProfile,
        name: AppRouteNames.athleteCompleteProfile,
        builder: (context, state) => const AthleteCompleteProfilePage(),
      ),
      GoRoute(
        path: AppRoutes.athleteProfileGoals,
        name: AppRouteNames.athleteProfileGoals,
        builder: (context, state) => const AthleteProfileGoalsPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteAchievements,
        name: AppRouteNames.athleteAchievements,
        builder: (context, state) => const AthleteAchievementsPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteSettings,
        name: AppRouteNames.athleteSettings,
        builder: (context, state) => const AthleteSettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteReferral,
        name: AppRouteNames.athleteReferral,
        builder: (context, state) => const AthleteReferralPage(),
      ),
      GoRoute(
        path: AppRoutes.appNews,
        name: AppRouteNames.appNews,
        builder: (context, state) => const AppNewsPage(),
      ),
      GoRoute(
        path: AppRoutes.birthdayGift,
        name: AppRouteNames.birthdayGift,
        builder: (context, state) => BirthdayGiftPage(
          year: int.tryParse(state.pathParameters['year'] ?? '') ??
              DateTime.now().year,
        ),
      ),
      GoRoute(
        path: AppRoutes.yearRecap,
        name: AppRouteNames.yearRecap,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: YearRecapPage(
            // Ano ilegível cai no corrente: a callable valida e responde.
            year: int.tryParse(state.pathParameters['year'] ?? '') ??
                DateTime.now().year,
          ),
          transitionsBuilder: (context, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      ),
      // Literal antes do :featureId (senão "stories" vira um id).
      GoRoute(
        path: AppRoutes.appNewsStories,
        name: AppRouteNames.appNewsStories,
        pageBuilder: (context, state) {
          final stories = state.extra;
          return CustomTransitionPage<AppNewsFeature>(
            key: state.pageKey,
            // Sem os stories em mãos (link, restauração), cai na lista.
            child: stories is AppNewsStories
                ? AppNewsStoriesPage(stories: stories)
                : const AppNewsPage(),
            transitionsBuilder: (context, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.appNewsDetail,
        name: AppRouteNames.appNewsDetail,
        builder: (context, state) => AppNewsDetailPage(
          featureId: state.pathParameters['featureId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.appGuide,
        name: AppRouteNames.appGuide,
        builder: (context, state) => const AppGuidePage(),
      ),
      GoRoute(
        path: AppRoutes.appGuideTopic,
        name: AppRouteNames.appGuideTopic,
        builder: (context, state) => AppGuideTopicPage(
          topicId: state.pathParameters['topicId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.blog,
        name: AppRouteNames.blog,
        builder: (context, state) => const BlogFeedPage(),
      ),
      // Literal antes do :postId (senão "salvos" vira um id).
      GoRoute(
        path: AppRoutes.blogSaved,
        name: AppRouteNames.blogSaved,
        builder: (context, state) => const BlogLibraryPage(),
      ),
      GoRoute(
        path: AppRoutes.blogPost,
        name: AppRouteNames.blogPost,
        builder: (context, state) => BlogPostPage(
          postId: state.pathParameters['postId']?.trim() ?? '',
        ),
      ),
      // Clube de Vantagens Nexa: a origem da visita (`?origem=`) acompanha o
      // clube, o parceiro e o formulário; sem ela (link direto) = deeplink.
      GoRoute(
        path: AppRoutes.benefitsClub,
        name: AppRouteNames.benefitsClub,
        builder: (context, state) => BenefitsClubPage(
          source: BenefitSource.fromQuery(
            state.uri.queryParameters[BenefitSource.queryParam],
          ),
        ),
      ),
      // Literais antes de `:partnerId` (senão "meus"/"busca" viram id de parceiro).
      GoRoute(
        path: AppRoutes.benefitsMine,
        name: AppRouteNames.benefitsMine,
        builder: (context, state) => const MyBenefitsPage(),
      ),
      GoRoute(
        path: AppRoutes.benefitsSearch,
        name: AppRouteNames.benefitsSearch,
        builder: (context, state) => const BenefitsSearchPage(),
      ),
      GoRoute(
        path: AppRoutes.benefitsPartner,
        name: AppRouteNames.benefitsPartner,
        builder: (context, state) => BenefitPartnerPage(
          partnerId: state.pathParameters['partnerId']?.trim() ?? '',
          source: BenefitSource.fromQuery(
            state.uri.queryParameters[BenefitSource.queryParam],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.benefitsPartnerLead,
        name: AppRouteNames.benefitsPartnerLead,
        builder: (context, state) => PartnerLeadFormPage(
          partnerId: state.pathParameters['partnerId']?.trim() ?? '',
          source: BenefitSource.fromQuery(
            state.uri.queryParameters[BenefitSource.queryParam],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.athleteCashback,
        name: AppRouteNames.athleteCashback,
        builder: (context, state) => const CashbackPage(),
      ),
      // Sorteio nexaGO: `?ref=` é o código de indicação do amigo que mandou o
      // link (vai no `joinRaffle`).
      GoRoute(
        path: AppRoutes.ladders,
        name: AppRouteNames.ladders,
        builder: (context, state) => const LadderListPage(),
      ),
      GoRoute(
        path: AppRoutes.ladderDetail,
        name: AppRouteNames.ladderDetail,
        builder: (context, state) => LadderPage(
          ladderId: state.pathParameters['ladderId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.ladderGroup,
        name: AppRouteNames.ladderGroup,
        builder: (context, state) => LadderGroupPage(
          ladderId: state.pathParameters['ladderId']?.trim() ?? '',
          groupId: state.pathParameters['groupId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.raffles,
        name: AppRouteNames.raffles,
        builder: (context, state) => const RaffleListPage(),
      ),
      GoRoute(
        path: AppRoutes.raffleDetail,
        name: AppRouteNames.raffleDetail,
        builder: (context, state) => RaffleDetailPage(
          raffleId: state.pathParameters['raffleId']?.trim() ?? '',
          refCode: state.uri.queryParameters['ref']?.trim(),
        ),
      ),
      GoRoute(
        path: AppRoutes.bookingWeatherChoice,
        name: AppRouteNames.bookingWeatherChoice,
        builder: (context, state) => BookingWeatherChoicePage(
          bookingId: state.pathParameters['bookingId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.bookingArenaReview,
        name: AppRouteNames.bookingArenaReview,
        // Aberta pela ilha da Agenda, a tela cresce da cápsula.
        pageBuilder: buildArenaReviewPage,
      ),
      GoRoute(
        path: AppRoutes.bookingDetailsById,
        name: AppRouteNames.bookingDetailsById,
        builder: (context, state) => BookingDetailsByIdPage(
          bookingId: state.pathParameters['bookingId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.athleteWaitlist,
        name: AppRouteNames.athleteWaitlist,
        builder: (context, state) => const AthleteWaitlistPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteCalendarSync,
        name: AppRouteNames.athleteCalendarSync,
        builder: (context, state) => const AthleteCalendarSyncPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteWeatherCredits,
        name: AppRouteNames.athleteWeatherCredits,
        builder: (context, state) => const WeatherCreditsPage(),
      ),
      GoRoute(
        path: AppRoutes.squad,
        name: AppRouteNames.squad,
        builder: (context, state) => const SquadPage(),
      ),
      GoRoute(
        path: AppRoutes.squadShare,
        name: AppRouteNames.squadShare,
        builder: (context, state) => const SquadSharePage(),
      ),
      GoRoute(
        path: AppRoutes.squadEarnings,
        name: AppRouteNames.squadEarnings,
        builder: (context, state) => const SquadEarningsPage(),
      ),
      GoRoute(
        path: AppRoutes.squadRanking,
        name: AppRouteNames.squadRanking,
        builder: (context, state) => const SquadRankingPage(),
      ),
      GoRoute(
        path: AppRoutes.squadBenefits,
        name: AppRouteNames.squadBenefits,
        builder: (context, state) => const SquadBenefitsPage(),
      ),
      GoRoute(
        path: AppRoutes.squadInvite,
        name: AppRouteNames.squadInvite,
        builder: (context, state) => SquadInvitePage(
          inviteId: state.pathParameters['inviteId'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.professorArenas,
        name: AppRouteNames.professorArenas,
        builder: (context, state) => const ProfessorMyArenasPage(),
      ),
      // Home do modo Centro de treinamento: as telas do centro em abas.
      GoRoute(
        path: AppRoutes.centerHome,
        name: AppRouteNames.centerHome,
        builder: (context, state) => const CenterModeShellPage(),
      ),
      GoRoute(
        path: AppRoutes.centerCoachMessages,
        name: AppRouteNames.centerCoachMessages,
        builder: (context, state) => CenterCoachMessagesPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachConversation,
        name: AppRouteNames.centerCoachConversation,
        builder: (context, state) => ConversationPage.center(
          conversationId: state.pathParameters['conversationId']?.trim() ?? '',
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachTeam,
        name: AppRouteNames.centerCoachTeam,
        builder: (context, state) => CenterCoachTeamPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachStudentContracts,
        name: AppRouteNames.centerCoachStudentContracts,
        builder: (context, state) => CenterCoachStudentContractsPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          studentId: state.pathParameters['studentId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachSubscription,
        name: AppRouteNames.centerCoachSubscription,
        builder: (context, state) => CenterCoachSubscriptionPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          studentId: state.pathParameters['studentId']?.trim() ?? '',
          subscriptionId: state.pathParameters['subscriptionId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachExitRequests,
        name: AppRouteNames.centerCoachExitRequests,
        builder: (context, state) => CenterCoachExitRequestsPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachExitRequest,
        name: AppRouteNames.centerCoachExitRequest,
        builder: (context, state) => CenterCoachExitRequestPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          requestId: state.pathParameters['requestId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachEnroll,
        name: AppRouteNames.centerCoachEnroll,
        builder: (context, state) => CenterCoachEnrollPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          studentId: (state.uri.queryParameters['aluno'] ?? '').trim().isEmpty
              ? null
              : state.uri.queryParameters['aluno']!.trim(),
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachClasses,
        name: AppRouteNames.centerCoachClasses,
        builder: (context, state) => CenterCoachClassesPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachAgenda,
        name: AppRouteNames.centerCoachAgenda,
        builder: (context, state) => CenterCoachAgendaPage(
          centerId: state.uri.queryParameters['centro']?.trim(),
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachSession,
        name: AppRouteNames.centerCoachSession,
        builder: (context, state) => CenterCoachCallPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          sessionId: state.pathParameters['sessionId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachCheckin,
        name: AppRouteNames.centerCoachCheckin,
        builder: (context, state) => CenterCoachCheckinPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachWaitlist,
        name: AppRouteNames.centerCoachWaitlist,
        builder: (context, state) => CenterCoachWaitlistPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      // `captacao/novo` antes de qualquer `captacao/:x`.
      GoRoute(
        path: AppRoutes.centerCoachNewLead,
        name: AppRouteNames.centerCoachNewLead,
        builder: (context, state) => CenterCoachNewLeadPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachLeads,
        name: AppRouteNames.centerCoachLeads,
        builder: (context, state) => CenterCoachLeadsPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachTrialReview,
        name: AppRouteNames.centerCoachTrialReview,
        builder: (context, state) => CenterCoachTrialReviewPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          sessionId: state.pathParameters['sessionId']?.trim() ?? '',
          trialKey: state.pathParameters['trialKey']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachFinance,
        name: AppRouteNames.centerCoachFinance,
        builder: (context, state) => CenterCoachFinancePage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachInvoice,
        name: AppRouteNames.centerCoachInvoice,
        builder: (context, state) => CenterCoachInvoicePage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          invoiceId: state.pathParameters['invoiceId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachAlerts,
        name: AppRouteNames.centerCoachAlerts,
        builder: (context, state) => CenterCoachAlertsPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachStudents,
        name: AppRouteNames.centerCoachStudents,
        builder: (context, state) => CenterCoachStudentsPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      // Antes de `alunos/:studentId`, senão "novo" vira id de aluno.
      GoRoute(
        path: AppRoutes.centerCoachNewStudent,
        name: AppRouteNames.centerCoachNewStudent,
        builder: (context, state) => CenterCoachNewStudentPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          thenEnroll: state.uri.queryParameters['matricular'] == '1',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachStudent,
        name: AppRouteNames.centerCoachStudent,
        builder: (context, state) => CenterCoachStudentPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          studentId: state.pathParameters['studentId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachToday,
        name: AppRouteNames.centerCoachToday,
        builder: (context, state) => CenterCoachTodayPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.centerCoachClass,
        name: AppRouteNames.centerCoachClass,
        builder: (context, state) => CenterCoachClassPage(
          centerId: state.pathParameters['centerId']?.trim() ?? '',
          classId: state.pathParameters['classId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.professorArenaLink,
        name: AppRouteNames.professorArenaLink,
        builder: (context, state) => ProfessorLinkDetailPage(
          linkId: state.pathParameters['linkId'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.professorLinkRequestSent,
        name: AppRouteNames.professorLinkRequestSent,
        builder: (context, state) => ProfessorLinkRequestSentPage(
          linkId: state.pathParameters['linkId'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.professorClassAttendance,
        name: AppRouteNames.professorClassAttendance,
        builder: (context, state) => TeacherClassAttendancePage(
          sessionId: state.pathParameters['sessionId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.professorClassClosed,
        name: AppRouteNames.professorClassClosed,
        builder: (context, state) => ProfessorClassClosedPage(
          sessionId: state.pathParameters['sessionId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.classStoryTag,
        name: AppRouteNames.classStoryTag,
        builder: (context, state) => ClassStoryTagPage(
          tagId: state.pathParameters['tagId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.community,
        name: AppRouteNames.community,
        builder: (context, state) =>
            const AthleteCommunityPage(standalone: true),
      ),
      GoRoute(
        path: AppRoutes.store,
        name: AppRouteNames.store,
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return StorePage(
            initialCategoryId: query['categoria'],
            initialCollectionId: query['colecao'],
            initialQuery: query['q'] ?? '',
          );
        },
      ),
      GoRoute(
        path: AppRoutes.storeSearch,
        name: AppRouteNames.storeSearch,
        builder: (context, state) => StoreSearchPage(
          initialQuery: state.uri.queryParameters['q'] ?? '',
        ),
      ),
      // Página do produto (tela 02). `?origem=` alimenta o
      // `loja_produto_view` (deep link chega sem: vai como `link`).
      GoRoute(
        path: AppRoutes.storeProduct,
        name: AppRouteNames.storeProduct,
        builder: (context, state) => StoreProductPage(
          productId: state.pathParameters['productId'] ?? '',
          origin: state.uri.queryParameters['origem'],
        ),
      ),
      // Personalizar (app 02b/02c): `?sku=` é o SKU escolhido na página do
      // produto. Sem SKU (ou SKU que sumiu), a aba "Cor e tam." pede a
      // escolha antes de adicionar.
      GoRoute(
        path: AppRoutes.storeCustomize,
        name: AppRouteNames.storeCustomize,
        builder: (context, state) => StoreCustomizePage(
          productId: state.pathParameters['productId'] ?? '',
          skuId: state.uri.queryParameters['sku'],
        ),
      ),
      // Todas as avaliações do produto: `?tamanho=` é o tamanho escolhido
      // na página do produto (filtro "Tamanho M").
      GoRoute(
        path: AppRoutes.storeProductReviews,
        name: AppRouteNames.storeProductReviews,
        builder: (context, state) => StoreProductReviewsPage(
          productId: state.pathParameters['productId'] ?? '',
          sizeValueId: state.uri.queryParameters['tamanho'],
        ),
      ),
      // Carrinho e checkout (app 03/04): cotação no servidor, só Pix.
      GoRoute(
        path: AppRoutes.storeCart,
        name: AppRouteNames.storeCart,
        builder: (context, state) => const StoreCartPage(),
      ),
      // Novo endereço / editar (app 05): `?id=` edita; volta com o id salvo.
      GoRoute(
        path: AppRoutes.storeAddress,
        name: AppRouteNames.storeAddress,
        builder: (context, state) => StoreAddressPage(
          addressId: state.uri.queryParameters['id'],
        ),
      ),
      // Meus pedidos (app 08).
      GoRoute(
        path: AppRoutes.storeOrders,
        name: AppRouteNames.storeOrders,
        builder: (context, state) => const StoreOrdersPage(),
      ),
      // Pedido (app 06 Pix · 07 retirada). O checkout manda o Pix pelo
      // `extra` (o espelho nasce ~1 s depois); sem ele (lista, push, deep
      // link), a tela lê só o espelho.
      GoRoute(
        path: AppRoutes.storeOrder,
        name: AppRouteNames.storeOrder,
        builder: (context, state) {
          final extra = state.extra;
          return StoreOrderPage(
            orderId: state.pathParameters['orderId'] ?? '',
            created: extra is StoreCreatedOrder ? extra : null,
          );
        },
      ),
      // Avaliar compra (app 08b/08c): um produto por vez, depois a retirada.
      GoRoute(
        path: AppRoutes.storeOrderReview,
        name: AppRouteNames.storeOrderReview,
        builder: (context, state) => StoreOrderReviewPage(
          orderId: state.pathParameters['orderId'] ?? '',
        ),
      ),
      // Favoritos (app 09): coração do header da vitrine.
      GoRoute(
        path: AppRoutes.storeFavorites,
        name: AppRouteNames.storeFavorites,
        builder: (context, state) => const StoreFavoritesPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteSportsLevels,
        name: AppRouteNames.athleteSportsLevels,
        builder: (context, state) => const AthleteSportsLevelsPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteNotificationSettings,
        name: AppRouteNames.athleteNotificationSettings,
        builder: (context, state) =>
            const AthleteNotificationSettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteNotifications,
        name: AppRouteNames.athleteNotifications,
        builder: (context, state) => const AthleteNotificationsPage(),
      ),
      GoRoute(
        path: AppRoutes.athletePrivacySecurity,
        name: AppRouteNames.athletePrivacySecurity,
        builder: (context, state) => const AthletePrivacySecurityPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteChangePassword,
        name: AppRouteNames.athleteChangePassword,
        builder: (context, state) => const AthleteChangePasswordPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteActiveSessions,
        name: AppRouteNames.athleteActiveSessions,
        builder: (context, state) => const AthleteActiveSessionsPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteQuest,
        name: AppRouteNames.athleteQuest,
        builder: (context, state) => const AthleteQuestPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteRankTrack,
        name: AppRouteNames.athleteRankTrack,
        builder: (context, state) => const SandRankTrackPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteHowItWorks,
        name: AppRouteNames.athleteHowItWorks,
        builder: (context, state) => HowItWorksPage(
          initialTab: HowItWorksTab.fromQuery(
            state.uri.queryParameters['aba'],
          ),
          origin: HowItWorksTab.fromQueryOrNull(
            state.uri.queryParameters['de'],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.athleteMatchHistory,
        name: AppRouteNames.athleteMatchHistory,
        builder: (context, state) => const AthleteMatchHistoryPage(),
        routes: [
          GoRoute(
            path: 'match/:matchId',
            name: AppRouteNames.athleteMatchDetail,
            builder: (context, state) {
              final matchId = state.pathParameters['matchId'] ?? '';
              final fromTournament = state.uri.queryParameters[
                      AppRoutes.matchDetailFromTournamentQuery] ==
                  '1';
              return AthleteMatchDetailPage(
                matchId: matchId,
                hideTournamentAction: fromTournament,
              );
            },
            routes: [
              GoRoute(
                path: 'play-by-play',
                name: AppRouteNames.athleteMatchPlayByPlay,
                builder: (context, state) {
                  final matchId = state.pathParameters['matchId'] ?? '';
                  return AthleteMatchPlayByPlayPage(matchId: matchId);
                },
              ),
            ],
          ),
          GoRoute(
            path: 'tournament/:tournamentId',
            name: AppRouteNames.athleteTournamentDetail,
            builder: (context, state) {
              final tournamentId = state.pathParameters['tournamentId'] ?? '';
              return AthleteTournamentDetailPage(tournamentId: tournamentId);
            },
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.athleteProfileUpdateSuccess,
        name: AppRouteNames.athleteProfileUpdateSuccess,
        builder: (context, state) => const AthleteProfileUpdateSuccessPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteOnboarding,
        redirect: (context, state) {
          final path = state.uri.path;
          // Só redireciona a raiz; redirect incondicional no pai bloqueia rotas filhas.
          if (path == AppRoutes.athleteOnboarding ||
              path == '${AppRoutes.athleteOnboarding}/') {
            return AppRoutes.athleteOnboardingWelcome;
          }
          return null;
        },
        routes: [
          GoRoute(
            path: 'welcome',
            name: AppRouteNames.athleteOnboardingWelcome,
            pageBuilder: (context, state) => AthleteOnboardingOpeningPage.page(
              OnboardingOpeningStage.welcome,
            ),
          ),
          GoRoute(
            path: 'primary-sport',
            name: AppRouteNames.athleteOnboardingPrimarySport,
            // Mesma página das boas-vindas: a credencial anda entre as duas.
            pageBuilder: (context, state) => AthleteOnboardingOpeningPage.page(
              OnboardingOpeningStage.primarySport,
            ),
          ),
          GoRoute(
            path: 'level',
            name: AppRouteNames.athleteOnboardingLevel,
            builder: (context, state) => const AthleteOnboardingLevelStep(),
          ),
          GoRoute(
            path: 'profile',
            name: AppRouteNames.athleteOnboardingProfile,
            builder: (context, state) => const AthleteOnboardingProfileStep(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.myTournaments,
        name: AppRouteNames.myTournaments,
        builder: (context, state) => const MyTournamentsPage(),
      ),
      GoRoute(
        path: AppRoutes.tournamentDiscoveryList,
        name: AppRouteNames.tournamentDiscoveryList,
        builder: (context, state) {
          final searchOpen =
              state.uri.queryParameters['search']?.trim() == '1';
          final query = state.uri.queryParameters['q']?.trim() ?? '';
          return TournamentDiscoveryListPage(
            initialSearchOpen: searchOpen,
            initialQuery: query,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.athleteRanking,
        name: AppRouteNames.athleteRanking,
        builder: (context, state) => AthleteRankingPage(
          storyRequest:
              RankingStoryRequest.fromQuery(state.uri.queryParameters),
        ),
      ),
      GoRoute(
        path: AppRoutes.athleteDiscover,
        name: AppRouteNames.athleteDiscover,
        builder: (context, state) => const AthleteDiscoverPage(),
      ),
      GoRoute(
        path: AppRoutes.teamDiscover,
        name: AppRouteNames.teamDiscover,
        builder: (context, state) => const TeamDiscoverPage(),
      ),
      GoRoute(
        path: AppRoutes.teamProfile,
        name: AppRouteNames.teamProfile,
        builder: (context, state) {
          final teamId = state.pathParameters['teamId']?.trim() ?? '';
          return TeamPublicProfilePage(teamId: teamId);
        },
      ),
      GoRoute(
        path: AppRoutes.organizersDirectory,
        name: AppRouteNames.organizersDirectory,
        builder: (context, state) => const OrganizersDirectoryPage(),
      ),
      GoRoute(
        path: AppRoutes.classDirectory,
        name: AppRouteNames.classDirectory,
        builder: (context, state) => const ClassDirectoryPage(),
      ),
      GoRoute(
        path: AppRoutes.classDirectoryArena,
        name: AppRouteNames.classDirectoryArena,
        builder: (context, state) => ClassProviderDetailPage(
          kind: ClassProviderKind.arena,
          id: state.pathParameters['arenaId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.classDirectoryCenter,
        name: AppRouteNames.classDirectoryCenter,
        builder: (context, state) => ClassProviderDetailPage(
          kind: ClassProviderKind.center,
          id: state.pathParameters['centerId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.organizerPublicProfile,
        name: AppRouteNames.organizerPublicProfile,
        builder: (context, state) {
          final organizerId =
              state.pathParameters['organizerId']?.trim() ?? '';
          return OrganizerPublicProfilePage(organizerId: organizerId);
        },
      ),
      GoRoute(
        path: AppRoutes.publicKocBoard,
        name: AppRouteNames.publicKocBoard,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId = state.pathParameters['categoryId']?.trim() ?? '';
          return PublicKocBoardPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.publicMatchLive,
        name: AppRouteNames.publicMatchLive,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final matchId = state.pathParameters['matchId']?.trim() ?? '';
          return PublicMatchLivePage(
            tournamentId: tournamentId,
            matchId: matchId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentDetail,
        name: AppRouteNames.tournamentDetail,
        builder: (context, state) {
          final id = state.pathParameters['tournamentId']?.trim() ?? '';
          return TournamentDetailPage(tournamentId: id);
        },
        routes: [
          GoRoute(
            path: 'categorias',
            name: AppRouteNames.tournamentCategories,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentCategoriesPage(tournamentId: id);
            },
            routes: [
              GoRoute(
                path: ':categoryId',
                name: AppRouteNames.tournamentCategoryView,
                builder: (context, state) {
                  final id =
                      state.pathParameters['tournamentId']?.trim() ?? '';
                  final categoryId =
                      state.pathParameters['categoryId']?.trim() ?? '';
                  return TournamentCategoryViewPage(
                    tournamentId: id,
                    categoryId: categoryId,
                  );
                },
                routes: [
                  GoRoute(
                    path: 'grupos/:poolId',
                    name: AppRouteNames.tournamentGroupView,
                    builder: (context, state) {
                      final id =
                          state.pathParameters['tournamentId']?.trim() ?? '';
                      final categoryId =
                          state.pathParameters['categoryId']?.trim() ?? '';
                      final poolId =
                          state.pathParameters['poolId']?.trim() ?? '';
                      return TournamentGroupViewPage(
                        tournamentId: id,
                        categoryId: categoryId,
                        poolId: poolId,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'focus',
            name: AppRouteNames.tournamentFocus,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return FocusShellPage(
                tournamentId: id,
                initialSection: focusSectionFromSlug(
                  state.uri.queryParameters[AppRoutes.focusSectionQuery],
                ),
              );
            },
          ),
          GoRoute(
            path: 'hoje',
            name: AppRouteNames.tournamentToday,
            // Aposentada em favor do Modo Focus. A rota fica como redirect
            // porque o app é distribuído por loja: uma versão já instalada
            // continua resolvendo este caminho, e três linhas custam menos que
            // um deep link morto num build antigo.
            redirect: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              if (id.isEmpty) return AppRoutes.discover;
              return '/torneios/$id/focus'
                  '?${AppRoutes.focusSectionQuery}=${FocusSection.agora.slug}';
            },
          ),
          GoRoute(
            path: 'minha-inscricao',
            name: AppRouteNames.tournamentMyRegistration,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return RegistrationCredentialPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'chave',
            name: AppRouteNames.tournamentBracket,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentBracketPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'grupos',
            name: AppRouteNames.tournamentGroups,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentGroupsPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'premiacao',
            name: AppRouteNames.tournamentPrizes,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentPrizesPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'podio',
            name: AppRouteNames.tournamentPodium,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentPodiumPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'avaliar',
            name: AppRouteNames.tournamentReview,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentReviewPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'atletas-inscritos',
            name: AppRouteNames.tournamentEnrolledAthletes,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentEnrolledAlbumPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'palpites',
            name: AppRouteNames.tournamentPredictions,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return TournamentPredictionsPage(tournamentId: id);
            },
          ),
          GoRoute(
            path: 'brindes',
            name: AppRouteNames.tournamentPrizeDraw,
            builder: (context, state) {
              final id = state.pathParameters['tournamentId']?.trim() ?? '';
              return PrizeDrawPage(tournamentId: id);
            },
            routes: [
              GoRoute(
                path: 'requisitos/:prizeId',
                name: AppRouteNames.tournamentPrizeDrawRequirements,
                builder: (context, state) => PrizeRequirementsPage(
                  tournamentId:
                      state.pathParameters['tournamentId']?.trim() ?? '',
                  prizeId: state.pathParameters['prizeId']?.trim() ?? '',
                ),
              ),
              GoRoute(
                path: 'story/:prizeId',
                name: AppRouteNames.tournamentPrizeDrawStory,
                builder: (context, state) => PrizeStoryPage(
                  tournamentId:
                      state.pathParameters['tournamentId']?.trim() ?? '',
                  prizeId: state.pathParameters['prizeId']?.trim() ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'destaque/:categoryId',
            name: AppRouteNames.tournamentVoting,
            builder: (context, state) => TournamentVotingPage(
              tournamentId: state.pathParameters['tournamentId']?.trim() ?? '',
              categoryId: state.pathParameters['categoryId']?.trim() ?? '',
            ),
            routes: [
              GoRoute(
                path: 'card',
                name: AppRouteNames.tournamentVotingCard,
                builder: (context, state) => VotingShareCardPage(
                  tournamentId:
                      state.pathParameters['tournamentId']?.trim() ?? '',
                  categoryId: state.pathParameters['categoryId']?.trim() ?? '',
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.tournamentDoubleEliminationBracket,
        name: AppRouteNames.tournamentDoubleEliminationBracket,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId = state.pathParameters['categoryId']?.trim() ?? '';
          return DoubleEliminationBracketPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistration,
        name: AppRouteNames.tournamentRegistration,
        // A rota não entrega mais tela: ela é o PORTEIRO do wizard. Lê o
        // estado, chama `resolveRegistrationStep` e se substitui pela etapa
        // certa. Os query params de sempre continuam valendo — nenhum dos
        // pontos de entrada existentes (push, convite aceito, Home, detalhe
        // do torneio, "minha inscrição") precisou mudar.
        builder: (context, state) {
          final id = state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId = state.uri.queryParameters['categoryId']?.trim();
          final registrationId =
              state.uri.queryParameters['registrationId']?.trim();
          final inviteId = state.uri.queryParameters['inviteId']?.trim();
          // `step` é PREFERÊNCIA, não ordem: o porteiro só obedece quando a
          // etapa pedida já está liberada. `waiting` ainda caduca quando a
          // dupla fecha — ver `RegistrationStepInput.requestedStepWaitingOnly`.
          final stepRequest = registrationStepFromParam(
            state.uri.queryParameters['step'],
          );
          return RegistrationGatePage(
            tournamentId: id,
            categoryId: categoryId,
            registrationId: registrationId,
            inviteId: inviteId,
            lgpdAccepted: state.uri.queryParameters['lgpd'] == '1',
            requestedStep: stepRequest?.step,
            requestedStepWaitingOnly: stepRequest?.waitingOnly ?? false,
            isFromHome: registrationIsFromHome(state.uri.queryParameters),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationCategory,
        name: AppRouteNames.tournamentRegistrationCategory,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId =
              state.uri.queryParameters['categoryId']?.trim() ?? '';
          return RegistrationCategoryPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationConsent,
        name: AppRouteNames.tournamentRegistrationConsent,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId =
              state.uri.queryParameters['categoryId']?.trim() ?? '';
          return RegistrationConsentPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationTerms,
        name: AppRouteNames.tournamentRegistrationTerms,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId =
              state.uri.queryParameters['categoryId']?.trim() ?? '';
          final lgpdAccepted = state.uri.queryParameters['lgpd'] == '1';
          return RegistrationTermsPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
            lgpdAccepted: lgpdAccepted,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationPartner,
        name: AppRouteNames.tournamentRegistrationPartner,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId =
              state.uri.queryParameters['categoryId']?.trim() ?? '';
          final registrationId = state.uri.queryParameters['registrationId']
              ?.trim();
          final lgpdAccepted = state.uri.queryParameters['lgpd'] == '1';
          return RegistrationPartnerPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
            registrationId:
                registrationId != null && registrationId.isNotEmpty
                ? registrationId
                : null,
            lgpdAccepted: lgpdAccepted,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationWaiting,
        name: AppRouteNames.tournamentRegistrationWaiting,
        // Aguardando a dupla. Aqui a inscrição normalmente NÃO existe (o
        // backend só a cria no aceite), então `registrationId` é opcional —
        // ele só aparece quando há reserva solo com convite em voo.
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId =
              state.uri.queryParameters['categoryId']?.trim() ?? '';
          final registrationId = state.uri.queryParameters['registrationId']
              ?.trim();
          final inviteId = state.uri.queryParameters['inviteId']?.trim();
          return RegistrationWaitingPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
            registrationId:
                registrationId != null && registrationId.isNotEmpty
                ? registrationId
                : null,
            inviteId: inviteId != null && inviteId.isNotEmpty
                ? inviteId
                : null,
            lgpdAccepted: state.uri.queryParameters['lgpd'] == '1',
            isFromHome: registrationIsFromHome(state.uri.queryParameters),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationUniform,
        name: AppRouteNames.tournamentRegistrationUniform,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final categoryId = state.uri.queryParameters['categoryId']?.trim() ?? '';
          final registrationId =
              state.uri.queryParameters['registrationId']?.trim() ?? '';
          // Sem inscrição não há onde gravar o uniforme: cai no porteiro, que
          // deriva o estado da categoria e abre o passo certo — mesma saída
          // defensiva da rota de pagamento logo abaixo.
          if (registrationId.isEmpty) {
            return RegistrationGatePage(
              tournamentId: tournamentId,
              categoryId: categoryId,
            );
          }
          return RegistrationUniformPage(
            tournamentId: tournamentId,
            categoryId: categoryId,
            registrationId: registrationId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationPayment,
        name: AppRouteNames.tournamentRegistrationPayment,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final registrationId =
              state.uri.queryParameters['registrationId']?.trim() ?? '';
          final categoryId = state.uri.queryParameters['categoryId']?.trim();
          // Sem inscrição não há o que pagar: cai no porteiro, que deriva o
          // estado da categoria e abre o passo que falta.
          if (registrationId.isEmpty) {
            return RegistrationGatePage(
              tournamentId: tournamentId,
              categoryId: categoryId,
            );
          }
          return TournamentRegistrationPaymentPage(
            tournamentId: tournamentId,
            registrationId: registrationId,
            categoryId: categoryId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationPix,
        name: AppRouteNames.tournamentRegistrationPix,
        builder: (context, state) {
          final extra = state.extra;
          if (extra is TournamentRegistrationPixArgs) {
            return TournamentRegistrationPixPage(
              args: extra,
              categoryId: state.uri.queryParameters['categoryId']?.trim(),
            );
          }

          // Fallback para restore/deeplink sem `extra`.
          final tournamentId = state.pathParameters['tournamentId']?.trim() ?? '';
          final registrationId =
              state.uri.queryParameters['registrationId']?.trim() ?? '';
          final categoryId = state.uri.queryParameters['categoryId']?.trim();
          final tournamentName =
              state.uri.queryParameters['tournamentName']?.trim() ?? '';
          final categoryName =
              state.uri.queryParameters['categoryName']?.trim() ?? '';
          final shareAmountRaw =
              state.uri.queryParameters['shareAmountReais']?.trim() ?? '';
          final shareAmount = double.tryParse(shareAmountRaw);
          final amountType =
              state.uri.queryParameters['amountType']?.trim() == 'full'
                  ? 'full'
                  : 'share';

          if (tournamentId.isNotEmpty &&
              registrationId.isNotEmpty &&
              tournamentName.isNotEmpty &&
              categoryName.isNotEmpty &&
              shareAmount != null &&
              shareAmount > 0) {
            return TournamentRegistrationPixPage(
              categoryId: categoryId,
              args: TournamentRegistrationPixArgs(
                registrationId: registrationId,
                tournamentId: tournamentId,
                tournamentName: tournamentName,
                categoryName: categoryName,
                shareAmountReais: shareAmount,
                amountType: amountType,
                ownShareReais: double.tryParse(
                  state.uri.queryParameters['ownShareReais']?.trim() ?? '',
                ),
                // Sem o parâmetro (link antigo) valem os dois; o servidor
                // recusa a forma desligada.
                onlinePaymentMethods: parseOnlinePaymentMethods(
                  state.uri.queryParameters['paymentMethods']?.split(','),
                ),
              ),
            );
          }

          // Dados incompletos para montar o PIX: quem sabe resolver a etapa
          // certa (inclusive esta) é o porteiro.
          return RegistrationGatePage(
            tournamentId: tournamentId,
            categoryId: categoryId,
            registrationId:
                registrationId.isNotEmpty ? registrationId : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationSuccess,
        name: AppRouteNames.tournamentRegistrationSuccess,
        builder: (context, state) {
          final tournamentId = state.pathParameters['tournamentId']?.trim() ?? '';
          final extra = state.extra;
          if (extra is TournamentRegistrationSuccessArgs) {
            return TournamentRegistrationSuccessPage(args: extra);
          }

          final registrationId =
              state.uri.queryParameters['registrationId']?.trim() ?? '';
          final tournamentName =
              state.uri.queryParameters['tournamentName']?.trim() ?? '';
          final categoryName =
              state.uri.queryParameters['categoryName']?.trim() ?? '';

          if (tournamentId.isNotEmpty &&
              registrationId.isNotEmpty &&
              tournamentName.isNotEmpty &&
              categoryName.isNotEmpty) {
            final paymentId =
                state.uri.queryParameters['paymentId']?.trim() ?? '';
            return TournamentRegistrationSuccessPage(
              args: TournamentRegistrationSuccessArgs(
                tournamentId: tournamentId,
                registrationId: registrationId,
                tournamentName: tournamentName,
                categoryName: categoryName,
                paymentId: paymentId.isEmpty ? null : paymentId,
              ),
            );
          }

          // Dados incompletos para montar o sucesso: quem sabe resolver a
          // etapa certa é o porteiro.
          return RegistrationGatePage(
            tournamentId: tournamentId,
            registrationId:
                registrationId.isNotEmpty ? registrationId : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentRegistrationDetail,
        name: AppRouteNames.tournamentRegistrationDetail,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final registrationId =
              state.pathParameters['registrationId']?.trim() ?? '';
          return RegistrationCredentialPage(
            tournamentId: tournamentId,
            registrationId: registrationId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentSubstitutionWizard,
        name: AppRouteNames.tournamentSubstitutionWizard,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final registrationId =
              state.pathParameters['registrationId']?.trim() ?? '';
          final start = state.extra;
          return TournamentSubstitutionWizardPage(
            tournamentId: tournamentId,
            registrationId: registrationId,
            start: start is PartnerSwapStart
                ? start
                : const PartnerSwapStart(),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentSubstitutionStatus,
        name: AppRouteNames.tournamentSubstitutionStatus,
        builder: (context, state) {
          final tournamentId =
              state.pathParameters['tournamentId']?.trim() ?? '';
          final inviteId = state.pathParameters['inviteId']?.trim() ?? '';
          return TournamentSubstitutionStatusPage(
            tournamentId: tournamentId,
            inviteId: inviteId,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentPartnerInvite,
        name: AppRouteNames.tournamentPartnerInvite,
        builder: (context, state) {
          final inviteId = state.pathParameters['inviteId']?.trim() ?? '';
          return TournamentPartnerInvitePage(inviteId: inviteId);
        },
      ),
      GoRoute(
        path: AppRoutes.tournamentExternalInvite,
        name: AppRouteNames.tournamentExternalInvite,
        builder: (context, state) {
          final id = state.pathParameters['externalInviteId']?.trim() ?? '';
          return TournamentExternalInvitePage(externalInviteId: id);
        },
      ),
      GoRoute(
        path: AppRoutes.leagueDetail,
        name: AppRouteNames.leagueDetail,
        builder: (context, state) {
          final id = state.pathParameters['leagueId']?.trim() ?? '';
          return LeagueDetailPage(leagueId: id);
        },
      ),
      GoRoute(
        path: '/arena',
        redirect: (context, state) {
          if (state.uri.path == '/arena') {
            return AppRoutes.arenaDashboard;
          }
          return null;
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ArenaShellPage(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.arenaDashboard,
                name: AppRouteNames.arenaDashboard,
                builder: (context, state) => const ArenaDashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.arenaSchedule,
                name: AppRouteNames.arenaSchedule,
                builder: (context, state) => const ArenaSchedulePage(),
                routes: [
                  GoRoute(
                    path: 'slot/:slotId',
                    name: AppRouteNames.arenaSlotDetail,
                    builder: (context, state) {
                      final extra = state.extra;
                      final args = extra is ArenaSlotDetailArgs ? extra : null;
                      if (args == null) {
                        return const Scaffold(
                          body: Center(
                            child: Text('Abra o detalhe a partir da agenda.'),
                          ),
                        );
                      }
                      return ArenaSlotDetailPage(args: args);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.arenaComandas,
                name: AppRouteNames.arenaComandas,
                builder: (context, state) => const ArenaComandasPage(),
                routes: [
                  GoRoute(
                    path: 'new/type',
                    name: AppRouteNames.arenaComandaNewType,
                    builder: (context, state) =>
                        const ArenaComandaNewTypePage(),
                  ),
                  GoRoute(
                    path: 'new/link',
                    name: AppRouteNames.arenaComandaNewLink,
                    builder: (context, state) =>
                        const ArenaComandaLinkBookingPage(),
                  ),
                  GoRoute(
                    path: 'new/customer',
                    name: AppRouteNames.arenaComandaNewCustomer,
                    builder: (context, state) =>
                        const ArenaComandaCustomerPage(),
                  ),
                  GoRoute(
                    path: 'new/review',
                    name: AppRouteNames.arenaComandaNewReview,
                    builder: (context, state) =>
                        const ArenaComandaReviewPage(),
                  ),
                  GoRoute(
                    path: 'opened',
                    name: AppRouteNames.arenaComandaOpened,
                    builder: (context, state) {
                      final extra = state.extra;
                      if (extra is! ArenaComandaCreatedArgs) {
                        return const Scaffold(
                          body: Center(
                            child: Text('Dados da comanda inválidos.'),
                          ),
                        );
                      }
                      return ArenaComandaOpenedPage(args: extra);
                    },
                  ),
                  GoRoute(
                    path: ':comandaId',
                    name: AppRouteNames.arenaComandaDetail,
                    builder: (context, state) {
                      final comandaId =
                          state.pathParameters['comandaId']?.trim() ?? '';
                      return ArenaComandaDetailPage(comandaId: comandaId);
                    },
                    routes: [
                      GoRoute(
                        path: 'quick-add',
                        name: AppRouteNames.arenaComandaQuickAdd,
                        builder: (context, state) {
                          final comandaId =
                              state.pathParameters['comandaId']?.trim() ?? '';
                          return ArenaComandaQuickAddPage(comandaId: comandaId);
                        },
                      ),
                      GoRoute(
                        path: 'payment',
                        name: AppRouteNames.arenaComandaPayment,
                        builder: (context, state) {
                          final comandaId =
                              state.pathParameters['comandaId']?.trim() ?? '';
                          return ArenaComandaPaymentPage(comandaId: comandaId);
                        },
                      ),
                      GoRoute(
                        path: 'closed',
                        name: AppRouteNames.arenaComandaClosed,
                        builder: (context, state) {
                          final extra = state.extra;
                          if (extra is! ArenaComandaClosedArgs) {
                            return const Scaffold(
                              body: Center(
                                child: Text('Dados da comanda inválidos.'),
                              ),
                            );
                          }
                          return ArenaComandaClosedPage(args: extra);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.arenaBookings,
                name: AppRouteNames.arenaBookings,
                builder: (context, state) => const ArenaBookingsPage(),
                routes: [
                  GoRoute(
                    path: 'detail/:bookingId',
                    name: AppRouteNames.arenaBookingDetail,
                    builder: (context, state) {
                      final bookingId = state.pathParameters['bookingId'] ?? '';
                      final extra = state.extra;
                      final initial =
                          extra is ArenaManagerBooking ? extra : null;
                      return ArenaBookingDetailsPage(
                        bookingId: bookingId,
                        initialBooking: initial,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'recurring',
                    name: AppRouteNames.arenaRecurring,
                    builder: (context, state) =>
                        const ArenaRecurringListPage(),
                    routes: [
                      GoRoute(
                        path: 'new',
                        name: AppRouteNames.arenaRecurringNew,
                        builder: (context, state) {
                          final extra = state.extra;
                          return ArenaRecurringFormPage(
                            args: extra is ArenaRecurringFormArgs
                                ? extra
                                : null,
                          );
                        },
                      ),
                      GoRoute(
                        path: 'created',
                        name: AppRouteNames.arenaRecurringCreated,
                        builder: (context, state) {
                          final extra = state.extra;
                          if (extra is! ArenaRecurringCreatedArgs) {
                            return const Scaffold(
                              body: Center(
                                child: Text(
                                  'Dados de confirmação inválidos.',
                                ),
                              ),
                            );
                          }
                          return ArenaRecurringCreatedSuccessPage(args: extra);
                        },
                      ),
                      GoRoute(
                        path: 'series/:seriesId',
                        name: AppRouteNames.arenaRecurringDetail,
                        builder: (context, state) {
                          final seriesId =
                              state.pathParameters['seriesId']?.trim() ?? '';
                          return ArenaRecurringDetailsPage(seriesId: seriesId);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'canceled',
                    name: AppRouteNames.arenaBookingCanceled,
                    builder: (context, state) {
                      final extra = state.extra;
                      if (extra is! ArenaBookingCanceledArgs) {
                        return const Scaffold(
                          body: Center(
                            child: Text('Dados de cancelamento inválidos.'),
                          ),
                        );
                      }
                      return ArenaBookingCanceledPage(args: extra);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.arenaSettings,
                name: AppRouteNames.arenaSettings,
                builder: (context, state) => const ArenaSettingsPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.arenaProfile,
        name: AppRouteNames.arenaProfile,
        builder: (context, state) => const ArenaProfilePage(),
      ),
      GoRoute(
        path: AppRoutes.arenaCourts,
        name: AppRouteNames.arenaCourts,
        builder: (context, state) => const ArenaCourtsPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaProducts,
        name: AppRouteNames.arenaProducts,
        builder: (context, state) => const ArenaProductsListPage(),
        routes: [
          GoRoute(
            path: 'new',
            name: AppRouteNames.arenaProductNew,
            builder: (context, state) => const ArenaProductFormPage(),
          ),
          GoRoute(
            path: 'stock',
            name: AppRouteNames.arenaProductStock,
            builder: (context, state) => const ArenaStockAlertsPage(),
          ),
          GoRoute(
            path: ':productId/edit',
            name: AppRouteNames.arenaProductEdit,
            builder: (context, state) {
              final productId = state.pathParameters['productId'] ?? '';
              return ArenaProductFormPage(productId: productId);
            },
          ),
          GoRoute(
            path: ':productId/restock',
            name: AppRouteNames.arenaProductRestock,
            builder: (context, state) {
              final productId = state.pathParameters['productId'] ?? '';
              return ArenaRestockPage(productId: productId);
            },
          ),
          GoRoute(
            path: 'deleted',
            name: AppRouteNames.arenaProductDeleted,
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! ArenaProductDeleteArgs) {
                return const Scaffold(
                  body: Center(
                    child: Text('Dados de exclusão inválidos.'),
                  ),
                );
              }
              return ArenaProductDeletedPage(args: extra);
            },
          ),
          GoRoute(
            path: 'movement-registered',
            name: AppRouteNames.arenaStockMovementRegistered,
            builder: (context, state) {
              final extra = state.extra;
              if (extra is! ArenaStockMovementRegisteredArgs) {
                return const Scaffold(
                  body: Center(
                    child: Text('Dados da movimentação inválidos.'),
                  ),
                );
              }
              return ArenaStockMovementRegisteredPage(args: extra);
            },
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.arenaFollowers,
        name: AppRouteNames.arenaFollowers,
        builder: (context, state) {
          final arenaId = state.uri.queryParameters['arenaId']?.trim() ?? '';
          return ArenaFollowersPage(arenaId: arenaId);
        },
      ),
      GoRoute(
        path: AppRoutes.arenaManagerReviews,
        name: AppRouteNames.arenaManagerReviews,
        builder: (context, state) => const ArenaReviewsManagementPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaOccupancyReport,
        name: AppRouteNames.arenaOccupancyReport,
        builder: (context, state) => const ArenaOccupancyReportPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaProfileEdit,
        name: AppRouteNames.arenaProfileEdit,
        builder: (context, state) => const ArenaEditProfilePage(),
      ),
      GoRoute(
        path: AppRoutes.arenaProfileUpdateSuccess,
        name: AppRouteNames.arenaProfileUpdateSuccess,
        builder: (context, state) => const ArenaProfileUpdateSuccessPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaAvailabilitySettings,
        name: AppRouteNames.arenaAvailabilitySettings,
        builder: (context, state) => const ArenaAvailabilitySettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaPayments,
        name: AppRouteNames.arenaPayments,
        builder: (context, state) => const ArenaPaymentsPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaPlan,
        name: AppRouteNames.arenaPlan,
        builder: (context, state) => const ArenaPlanPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaMonthGoal,
        name: AppRouteNames.arenaMonthGoal,
        builder: (context, state) => const ArenaMonthGoalPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaSubscriptionPending,
        name: AppRouteNames.arenaSubscriptionPending,
        builder: (context, state) {
          final extra = state.extra;
          if (extra is! ArenaSubscriptionPendingArgs) {
            return const Scaffold(
              body: Center(
                child: Text('Dados de pagamento inválidos.'),
              ),
            );
          }
          return ArenaSubscriptionPendingPage(args: extra);
        },
      ),
      GoRoute(
        path: AppRoutes.arenaPlanActivated,
        name: AppRouteNames.arenaPlanActivated,
        builder: (context, state) {
          final extra = state.extra;
          if (extra is! ArenaPlanActivatedArgs) {
            return const Scaffold(
              body: Center(
                child: Text('Dados de ativação inválidos.'),
              ),
            );
          }
          return ArenaPlanActivatedPage(args: extra);
        },
      ),
      GoRoute(
        path: AppRoutes.arenaAvailabilitySlotsSuccess,
        name: AppRouteNames.arenaAvailabilitySlotsSuccess,
        builder: (context, state) => const ArenaAvailabilitySlotsSuccessPage(),
      ),
      GoRoute(
        path: AppRoutes.arenaClubs,
        name: AppRouteNames.arenaClubs,
        builder: (context, state) => const ArenaClubsPage(),
        routes: [
          GoRoute(
            path: 'new',
            name: AppRouteNames.arenaClubNew,
            builder: (context, state) => const ArenaClubFormPage(),
          ),
          GoRoute(
            path: 'session/:sessionId',
            name: AppRouteNames.arenaClubSession,
            builder: (context, state) {
              final sessionId =
                  state.pathParameters['sessionId']?.trim() ?? '';
              return ArenaClubSessionPage(sessionId: sessionId);
            },
          ),
          GoRoute(
            path: ':clubId',
            name: AppRouteNames.arenaClubDetail,
            builder: (context, state) {
              final clubId = state.pathParameters['clubId']?.trim() ?? '';
              return ArenaClubDetailsPage(clubId: clubId);
            },
            routes: [
              GoRoute(
                path: 'edit',
                name: AppRouteNames.arenaClubEdit,
                builder: (context, state) {
                  final clubId =
                      state.pathParameters['clubId']?.trim() ?? '';
                  return ArenaClubFormPage(clubId: clubId);
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.arenaClasses,
        name: AppRouteNames.arenaClasses,
        builder: (context, state) => const ArenaClassesPage(),
        routes: [
          GoRoute(
            path: 'session/:sessionId',
            name: AppRouteNames.arenaClassSession,
            builder: (context, state) {
              final sessionId =
                  state.pathParameters['sessionId']?.trim() ?? '';
              return ArenaClassAttendancePage(sessionId: sessionId);
            },
          ),
          GoRoute(
            path: 'student/:studentId',
            name: AppRouteNames.arenaClassStudent,
            builder: (context, state) {
              final studentId =
                  state.pathParameters['studentId']?.trim() ?? '';
              return ArenaClassStudentPage(
                studentId: studentId,
                classId: state.uri.queryParameters['classId'],
              );
            },
          ),
          GoRoute(
            path: 'charges',
            name: AppRouteNames.arenaClassCharges,
            builder: (context, state) => const ArenaClassChargesPage(),
          ),
          GoRoute(
            path: 'messages',
            name: AppRouteNames.arenaClassMessages,
            builder: (context, state) => const ArenaClassMessagesPage(),
            routes: [
              GoRoute(
                path: ':conversationId',
                name: AppRouteNames.arenaClassConversation,
                builder: (context, state) => ConversationPage.arenaClasses(
                  conversationId:
                      state.pathParameters['conversationId']?.trim() ?? '',
                  initialDraft:
                      state.extra is String ? state.extra as String : null,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'enroll',
            name: AppRouteNames.arenaClassEnroll,
            builder: (context, state) {
              final extra = state.extra;
              return ArenaClassEnrollPage(
                seed: extra is ArenaClassEnrollSeed ? extra : null,
              );
            },
          ),
          // Repasse dos professores: guard de area = financeiro.
          GoRoute(
            path: 'payouts',
            name: AppRouteNames.arenaClassPayouts,
            builder: (context, state) => ArenaClassPayoutsPage(
              month: state.uri.queryParameters['month'],
            ),
            routes: [
              GoRoute(
                path: ':teacherId',
                name: AppRouteNames.arenaClassTeacherPayout,
                builder: (context, state) => ArenaClassTeacherPayoutPage(
                  teacherId: state.pathParameters['teacherId']?.trim() ?? '',
                  month: state.uri.queryParameters['month'],
                ),
              ),
            ],
          ),
        ],
      ),
      // Profissionais (vínculos com professores): guard de area = perfil.
      GoRoute(
        path: AppRoutes.arenaProfessionals,
        name: AppRouteNames.arenaProfessionals,
        builder: (context, state) => const ArenaProfessionalsPage(),
        routes: [
          GoRoute(
            path: ':linkId',
            name: AppRouteNames.arenaProfessionalDetail,
            builder: (context, state) => ArenaProfessionalDetailPage(
              linkId: state.pathParameters['linkId']?.trim() ?? '',
            ),
            routes: [
              // D4: canal com o professor (push `conversation_message`).
              GoRoute(
                path: 'conversa',
                name: AppRouteNames.arenaProfessionalConversation,
                builder: (context, state) => ConversationPage.arena(
                  linkId: state.pathParameters['linkId']?.trim() ?? '',
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.clubSessionsDiscovery,
        name: AppRouteNames.clubSessionsDiscovery,
        builder: (context, state) => const ClubSessionsDiscoveryPage(),
      ),
      GoRoute(
        path: AppRoutes.clubSession,
        name: AppRouteNames.clubSession,
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']?.trim() ?? '';
          return ClubSessionDetailPage(sessionId: sessionId);
        },
        routes: [
          GoRoute(
            path: 'pix',
            name: AppRouteNames.clubSessionPix,
            builder: (context, state) {
              final sessionId =
                  state.pathParameters['sessionId']?.trim() ?? '';
              return ClubSessionPixPage(sessionId: sessionId);
            },
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.arenaDetail,
        name: AppRouteNames.arenaDetail,
        builder: (context, state) {
          final arenaId = state.pathParameters['arenaId']!;
          final extra = state.extra;
          ArenaListItem? initial;
          var isBestPrice = state.uri.queryParameters['bestPrice'] == '1';
          if (extra is ArenaDetailRouteExtra) {
            initial = extra.arena;
            isBestPrice = isBestPrice || extra.isBestPrice;
          } else if (extra is ArenaListItem) {
            initial = extra;
          }
          return ArenaDetailPage(
            arenaId: arenaId,
            initialArena: initial?.id == arenaId ? initial : null,
            isBestPrice: isBestPrice,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.arenaSlots,
        name: AppRouteNames.arenaSlots,
        builder: (context, state) {
          final arenaId = state.pathParameters['arenaId']!;
          final extra = state.extra;
          final initial = extra is ArenaListItem ? extra : null;
          final query = state.uri.queryParameters;
          final initialCourtId = query['courtId']?.trim();
          final initialStartTime = query['startTime']?.trim();
          final rawDate = query['date']?.trim();
          DateTime? initialDate;
          if (rawDate != null && rawDate.length >= 10) {
            final parsed = DateTime.tryParse(rawDate.substring(0, 10));
            if (parsed != null) {
              initialDate = DateTime(parsed.year, parsed.month, parsed.day);
            }
          }
          return SlotsPage(
            arenaId: arenaId,
            initialArena: initial?.id == arenaId ? initial : null,
            initialDate: initialDate,
            initialCourtId: (initialCourtId == null || initialCourtId.isEmpty)
                ? null
                : initialCourtId,
            initialStartTime:
                (initialStartTime == null || initialStartTime.isEmpty)
                    ? null
                    : initialStartTime,
            forceCourtChoice: query['escolher'] == 'quadra',
            initialSport: query['esporte']?.trim(),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.arenaReviews,
        name: AppRouteNames.arenaReviews,
        builder: (context, state) {
          final arenaId = state.pathParameters['arenaId'] ?? '';
          final arenaName = state.uri.queryParameters['arenaName']?.trim();
          final arenaCity = state.uri.queryParameters['arenaCity']?.trim();
          return ArenaReviewsPage(
            arenaId: arenaId,
            arenaName: arenaName,
            arenaCity: arenaCity,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.arenaBookingConfirm,
        name: AppRouteNames.arenaBookingConfirm,
        builder: (context, state) {
          final arenaId = state.pathParameters['arenaId']!;
          final extra = state.extra;
          final args = extra is ArenaBookingConfirmArgs ? extra : null;
          return ArenaBookingConfirmPage(arenaId: arenaId, args: args);
        },
      ),
      GoRoute(
        path: AppRoutes.arenaBookingPix,
        name: AppRouteNames.arenaBookingPix,
        builder: (context, state) {
          final arenaId = state.pathParameters['arenaId']!;
          final extra = state.extra;
          if (extra is! ArenaBookingPixArgs) {
            return const Scaffold(
              body: Center(child: Text('Dados de pagamento inválidos.')),
            );
          }
          return ArenaBookingPixPage(arenaId: arenaId, args: extra);
        },
      ),
      GoRoute(
        path: AppRoutes.arenaBookingSuccess,
        name: AppRouteNames.arenaBookingSuccess,
        builder: (context, state) {
          final extra = state.extra;
          final args = extra is BookingSuccessArgs ? extra : null;
          return BookingSuccessPage(args: args);
        },
      ),
      GoRoute(
        path: AppRoutes.arenaBookingBlocked,
        name: AppRouteNames.arenaBookingBlocked,
        builder: (context, state) {
          final arenaId = state.pathParameters['arenaId']!;
          final msg = state.uri.queryParameters['message']?.trim();
          return BookingBlockedPage(
            arenaId: arenaId,
            message: (msg == null || msg.isEmpty) ? null : msg,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.bookingSuccess,
        name: AppRouteNames.bookingSuccess,
        builder: (context, state) {
          final extra = state.extra;
          final args = extra is BookingSuccessArgs ? extra : null;
          return BookingSuccessPage(args: args);
        },
      ),
      // Avaliações recebidas pelo atleta (push `professor_evaluation`).
      GoRoute(
        path: AppRoutes.athleteEvaluations,
        name: AppRouteNames.athleteEvaluations,
        builder: (context, state) => const AthleteEvaluationsPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteEvaluation,
        name: AppRouteNames.athleteEvaluation,
        builder: (context, state) => AthleteEvaluationPage(
          evaluationId: state.pathParameters['evaluationId']?.trim() ?? '',
        ),
      ),
      // Treinos do atleta (entrada pela Início): shell próprio + telas
      // empilhadas. Ver `athleteTrainingRoutes`.
      ...athleteTrainingRoutes(),
      // Planos de horário da arena (A1 · A2 · A3) — `/planos-horario/...`
      // e `/meus-planos-horario` (destino dos pushes dos planos).
      ...schedulePlansRoutes(),
      // Contratos de aulas: contratar plano + assinar (atleta) e os contratos
      // do atleta e do professor. Fora de `/athlete/`: abrem em qualquer papel.
      GoRoute(
        path: AppRoutes.classPlanSignup,
        name: AppRouteNames.classPlanSignup,
        builder: (context, state) => ClassPlanSignupPage(
          arenaId: state.pathParameters['arenaId']?.trim() ?? '',
          planId: state.uri.queryParameters['plano']?.trim(),
        ),
      ),
      GoRoute(
        path: AppRoutes.classAgreements,
        name: AppRouteNames.classAgreements,
        builder: (context, state) => const ClassAgreementsPage(),
      ),
      GoRoute(
        path: AppRoutes.classAgreement,
        name: AppRouteNames.classAgreement,
        builder: (context, state) => ClassAgreementPage(
          agreementId: state.pathParameters['agreementId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.classCancel,
        name: AppRouteNames.classCancel,
        builder: (context, state) => ClassCancelPage(
          enrollmentId: state.pathParameters['enrollmentId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.myArenaContract,
        name: AppRouteNames.myArenaContract,
        builder: (context, state) => MyArenaContractPage(
          contractId: state.uri.queryParameters['id']?.trim(),
        ),
      ),
      // Cobranças do atleta (menu da conta, Início e Treinos).
      ...athleteBillingRoutes(),
      ...paymentCardRoutes(),
      // Plano da aula publicado pelo professor (push `lesson_plan_published`).
      GoRoute(
        path: AppRoutes.athleteLessonPlans,
        name: AppRouteNames.athleteLessonPlans,
        builder: (context, state) => const AthleteLessonPlansPage(),
      ),
      GoRoute(
        path: AppRoutes.athleteLessonPlan,
        name: AppRouteNames.athleteLessonPlan,
        builder: (context, state) => AthleteLessonPlanPage(
          viewId: state.pathParameters['viewId']?.trim() ?? '',
        ),
      ),
      // Particulares do atleta (push `professor_private_lesson`) e o
      // agendamento com um professor.
      GoRoute(
        path: AppRoutes.athletePrivateLessons,
        name: AppRouteNames.athletePrivateLessons,
        builder: (context, state) => const AthletePrivateLessonsPage(),
        routes: [
          GoRoute(
            path: 'agendar/:professorUid',
            name: AppRouteNames.athletePrivateLessonBook,
            builder: (context, state) => AthletePrivateLessonBookPage(
              professorUid:
                  state.pathParameters['professorUid']?.trim() ?? '',
              professorName: state.extra is String
                  ? state.extra! as String
                  : null,
            ),
          ),
        ],
      ),
      // Mensagens do atleta com os professores (modo Atleta).
      GoRoute(
        path: AppRoutes.athleteMessages,
        name: AppRouteNames.athleteMessages,
        builder: (context, state) =>
            const MessagesInboxPage(professorMode: false),
        routes: [
          GoRoute(
            path: ':conversationId',
            name: AppRouteNames.athleteConversation,
            builder: (context, state) => ConversationPage(
              conversationId:
                  state.pathParameters['conversationId']?.trim() ?? '',
              professorMode: false,
            ),
          ),
        ],
      ),
      // Comunicado do professor para o aluno (push `professor_notice`).
      GoRoute(
        path: AppRoutes.professorNoticeForStudent,
        name: AppRouteNames.professorNoticeForStudent,
        builder: (context, state) => ProfessorNoticeStudentPage(
          noticeId: state.pathParameters['noticeId']?.trim() ?? '',
        ),
      ),
      // Pagamento ao professor confirmado (B17) e comprovante (B19).
      GoRoute(
        path: AppRoutes.lessonPaymentConfirmed,
        name: AppRouteNames.lessonPaymentConfirmed,
        builder: (context, state) => LessonPaymentConfirmedPage(
          chargeId: state.pathParameters['chargeId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.lessonPaymentReceipt,
        name: AppRouteNames.lessonPaymentReceipt,
        builder: (context, state) => LessonPaymentReceiptPage(
          chargeId: state.pathParameters['chargeId']?.trim() ?? '',
        ),
      ),
      // Convite do professor para a carteira dele (push
      // `professor_student_invite`); o atleta aceita ou recusa.
      GoRoute(
        path: AppRoutes.professorStudentInvite,
        name: AppRouteNames.professorStudentInvite,
        builder: (context, state) => ProfessorStudentInvitePage(
          professorUid: state.pathParameters['professorUid']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.bookingInvite,
        name: AppRouteNames.bookingInvite,
        builder: (context, state) {
          final inviteId = state.pathParameters['inviteId']!;
          return BookingInvitePage(inviteId: inviteId);
        },
      ),
      GoRoute(
        path: AppRoutes.bookingSharePayment,
        name: AppRouteNames.bookingSharePayment,
        builder: (context, state) => BookingSharePaymentPage(
          bookingId: state.pathParameters['bookingId']?.trim() ?? '',
          shareId: state.pathParameters['shareId']?.trim() ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.lancarPlacar,
        name: AppRouteNames.lancarPlacar,
        builder: (context, state) => LancarPlacarRoutePage(
          bookingId: state.pathParameters['bookingId'] ?? '',
        ),
      ),
      // Endereço do #781 ("Conferir placar"): push antigo ainda aponta pra cá.
      GoRoute(
        path: AppRoutes.bookingResultReview,
        name: AppRouteNames.bookingResultReview,
        builder: (context, state) => PeladaDetailPage(
          bookingId: state.pathParameters['bookingId'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.peladaDetail,
        name: AppRouteNames.peladaDetail,
        builder: (context, state) => PeladaDetailPage(
          bookingId: state.pathParameters['bookingId'] ?? '',
        ),
      ),
      GoRoute(
        path: AppRoutes.athletePeladas,
        name: AppRouteNames.athletePeladas,
        builder: (context, state) => PeladasHistoryPage(
          userId: state.uri.queryParameters['userId'] ?? '',
        ),
      ),
      // Bora Jogar — hub, builder (literal antes do :matchId) e detalhe.
      GoRoute(
        path: AppRoutes.friendlyMatchHub,
        name: AppRouteNames.friendlyMatchHub,
        builder: (context, state) => const FriendlyMatchHubPage(),
      ),
      GoRoute(
        path: AppRoutes.friendlyMatchNew,
        name: AppRouteNames.friendlyMatchNew,
        builder: (context, state) {
          final toUid = state.uri.queryParameters['toUid'] ?? '';
          final toName = state.uri.queryParameters['toName'] ?? 'Atleta';
          return FriendlyMatchInviteBuilderPage(toUid: toUid, toName: toName);
        },
      ),
      GoRoute(
        path: AppRoutes.friendlyMatchDetail,
        name: AppRouteNames.friendlyMatchDetail,
        builder: (context, state) {
          final matchId = state.pathParameters['matchId']!;
          return FriendlyMatchDetailPage(matchId: matchId);
        },
      ),
    ],
  );
});

Future<IdTokenResult?> _safeGetIdTokenResult(Ref ref, User user) async {
  try {
    // Token EM CACHE (sem rede). O `redirect` roda em toda navegação e só usa
    // os claims (papéis), que mudam raramente — forçar refresh aqui custava uma
    // ida ao servidor por troca de tela. O refresh forçado acontece uma vez no
    // pós-login (resolvePostLoginDestination) e na troca/concessão de papel.
    return await user.getIdTokenResult(false);
  } on FirebaseAuthException {
    // Qualquer FirebaseAuthException aqui significa sessão inutilizável — inclusive
    // conta apagada no backend, que no Android às vezes chega como código genérico
    // 'unknown' em vez de 'user-not-found'. Deslogar de verdade (não só devolver
    // null) evita o app ficar preso repetindo leituras/escritas no Firestore com um
    // uid morto.
    try {
      await ref.read(appSignOutProvider)();
    } catch (_) {
      // Best-effort: mesmo se o signOut falhar, seguimos tratando como deslogado.
    }
    return null;
  }
}

/// Parâmetro de query aparado; vazio vira `null`.
String? _queryOrNull(GoRouterState state, String key) {
  final v = state.uri.queryParameters[key]?.trim();
  return v == null || v.isEmpty ? null : v;
}
