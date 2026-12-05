import 'package:get/get.dart';

class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    // ════════════════════════════════════════════════════════════
    //  ENGLISH
    // ════════════════════════════════════════════════════════════
    'en_US': {
      // ───────── 1. ONBOARDING ─────────
      // Language pick
      'choose_language': 'Choose your language',
      'choose_language_subtitle': 'You can change this later in settings.',
      // Common
      'onb_tagline': 'THINK  •  TRACE  •  ESCAPE',
      'game_feature': 'GAME FEATURE',
      'what_you_get': 'WHAT YOU GET',
      // Slide 1
      'onb1_title': 'Think Before\nYou Escape.',
      'onb1_subtitle':
          'Study every arrow, find the right direction, and clear the board with smart moves.',
      'onb1_label': 'SMART PUZZLES',
      'onb1_badge': 'BRAIN POWER',
      'onb1_feature_title': 'Every move matters',
      'onb1_feature_desc': 'Plan your path before tapping.',
      'onb1_h1': 'Unique puzzle layouts',
      'onb1_h2': 'Strategic arrow movement',
      'onb1_h3': 'Brain-training challenges',
      // Slide 2
      'onb2_title': 'Race Against\nThe Clock.',
      'onb2_subtitle':
          'Beat the timer, make quick decisions, and prove your puzzle-solving speed.',
      'onb2_label': 'TIME CHALLENGE',
      'onb2_badge': 'SPEED MODE',
      'onb2_feature_title': 'Every second counts',
      'onb2_feature_desc': 'Think fast and escape before time runs out.',
      'onb2_h1': 'Time-based challenges',
      'onb2_h2': 'Fast decision making',
      'onb2_h3': 'Beat your best performance',
      // Slide 3
      'onb3_title': 'Master Every\nChallenge.',
      'onb3_subtitle':
          'Unlock new levels, collect rewards, and become the ultimate arrow escape master.',
      'onb3_label': 'UNLOCK & REWARD',
      'onb3_badge': 'LEVEL UP',
      'onb3_feature_title': 'Your journey awaits',
      'onb3_feature_desc': 'Complete levels and earn exciting rewards.',
      'onb3_h1': 'Unlock new challenges',
      'onb3_h2': 'Earn coins and bonuses',
      'onb3_h3': 'Track your progress',
      // Buttons
      'onb_ready': 'READY',
      'onb_next': 'NEXT',
      'onb_lets_play': "LET'S PLAY",
      'onb_continue': 'CONTINUE',

      // ───────── 2. INTRO / MODE SELECTION ─────────
      // Header
      'app_name': 'Arrow Escape',
      'app_tagline': 'Think • Trace • Escape',
      'intro_heading': 'How do you want\nto play today?',
      'intro_subheading':
          'Swipe to explore modes. Your progress is saved separately for each one.',
      // Taglines
      'tagline_normal': 'PLAY YOUR WAY',
      'tagline_timed': 'RACE THE CLOCK',
      'tagline_speed': 'GO ALL IN',
      // Subtitles
      'subtitle_normal':
          'Take your time, read the maze and find the perfect path. No timer — just smart moves and a lives system.',
      'subtitle_timed':
          'Every level is a race against time. Plan quickly and stay sharp, and beat the clock.',
      'subtitle_speed':
          'Clear as many puzzles as possible before your session ends. Endless boards — beat your record.',
      // Details
      'detail_lives': '@count lives',
      'detail_time_limit': 'Time limit per level',
      'detail_seconds': '@count seconds',
      // Features
      'feature_no_timer': 'No timer',
      'feature_lives_system': 'Lives system',
      'feature_relaxed_pace': 'Relaxed pace',
      'feature_countdown': 'Countdown',
      'feature_quick_decisions': 'Quick decisions',
      'feature_beat_clock': 'Beat the clock',
      'feature_one_session': 'One session',
      'feature_endless_puzzles': 'Endless puzzles',
      'feature_beat_record': 'Beat your record',
      // Buttons / state
      'cta_start_playing': 'Start playing',
      'cta_start_challenge': 'Start challenge',
      'cta_start_speed_run': 'Start speed run',
      'continue_level': 'Continue Level @level',
      'selected': 'Selected',
      'select': 'Select',
      // Progress
      'your_progress': 'Your progress',
      'cleared_count': '@count cleared',
      'stars_earned': '@count stars earned',
      'level_to_milestone_one': '@count level to milestone @milestone',
      'level_to_milestone_other': '@count levels to milestone @milestone',

      // ───────── 3. LEVEL JOURNEY ─────────
      'level_journey': 'Level Journey',
      'your_adventure': 'Your adventure',
      'levels_completed': '@count levels completed',
      'completed_count': '@count completed',
      'stars_count': '@count stars',
      'level_number': 'Level @level',
      'unlock_more_levels': 'Complete more levels to unlock the next levels!',
      'current': 'Current',
      'completed': 'Completed',
      'level': 'Level',
      'not_unlocked': 'Not unlocked',
      'level_locked': 'Level locked',
      'level_locked_message':
          'Complete the previous levels to unlock this level.',

      // ───────── 4. GAME SCREEN ─────────
      // HUD
      'ad_badge': 'AD',
      'level_title': 'LEVEL @level',
      'arrows': 'Arrows',
      'arrows_left': '@count left',
      // Combo texts
      'combo_incredible': 'INCREDIBLE!',
      'combo_brilliant': 'BRILLIANT!',
      'combo_awesome': 'AWESOME!',
      'combo_excellent': 'EXCELLENT!',
      'combo_great': 'GREAT!',
      'combo_cool': 'COOL!',
      'combo_streak': 'COMBO STREAK',
      'perfect_move': 'PERFECT MOVE',
      // Pop-ups
      'pop_halfway': 'HALFWAY!',
      'pop_halfway_label': '50% CLEARED',
      'pop_almost': 'ALMOST THERE!',
      'pop_left': '@count LEFT',
      'pop_hint': 'HINT',
      'pop_oops': 'OOPS!',
      'pop_wrong_move': 'Wrong move',
      'pop_master': 'MASTER!',
      'pop_bonus_clears': '+@count BONUS CLEARS',
      // Ad / restart dialogs
      'ad_not_ready': 'Ad not ready',
      'ad_not_ready_message': 'Please try again in a moment.',
      'no_restarts_left': 'No restarts left',
      'no_restarts_message': 'You have used all your restarts.',
      // Tutorial showcase
      'showcase_progress_desc':
          'See how many arrows are left, plus your hearts or timer.',
      'restart': 'Restart',
      'showcase_restart_desc':
          'Start the level over. Watch an ad to get more restarts.',
      'hint': 'Hint',
      'showcase_hint_desc': 'Stuck? Highlights an arrow you can safely tap.',
      'grid': 'Grid',
      'showcase_grid_desc': 'Show or hide the grid lines.',
      'zoom': 'Zoom',
      'showcase_zoom_desc': 'Zoom in or out on big boards.',
      'skip': 'Skip',
      'next': 'Next',
      'got_it': 'Got it',

      // ───────── 5. RESULT DIALOG ─────────
      // Titles
      'result_level_cleared': 'Level cleared!',
      'result_times_up': "Time's up!",
      'result_limit_reached': 'Limit reached',
      'result_out_of_lives': 'Out of lives',
      // Messages
      'result_msg_won': 'Nice work. Ready for the next one?',
      'result_msg_time': 'The timer ran out before you finished. Try again!',
      'result_msg_limit': 'You made @count wrong moves. Try again!',
      'result_msg_limit_default': 'Too many wrong moves. Give it another go!',
      'result_msg_lives': 'That was your last heart. Try again from the start.',
      // Buttons
      'next_level': 'Next level',
      'try_again': 'Try again',
      'play_again': 'Play again',
      'start_over': 'Start over',
      'watch_ad_continue': 'Watch Ad & Continue',
      // Rewards
      'new_best_time': 'New best time!',
      'level_reward': 'LEVEL REWARD',
      'coins_earned': '+@count coins',
      'balance': 'BALANCE',
      'bonus_claimed': 'Bonus claimed!',

      // ───────── 6. SETTINGS ─────────
      // Header
      'settings': 'Settings',
      'customize_experience': 'Customize your game experience',
      // Gameplay
      'gameplay': 'Gameplay',
      'sound_effects': 'Sound Effects',
      'sound_effects_subtitle': 'Sounds during gameplay',
      'system_tap_sound': 'System Tap Sound',
      'system_tap_subtitle': 'Native click sound when tapping',
      'vibration': 'Vibration',
      'vibration_subtitle': 'Haptic feedback on moves',
      'default_game_mode': 'Default Game Mode',
      'normal_mode': 'Normal Mode',
      'timed_challenge': 'Timed Challenge',
      'speed_run': 'Speed Run',
      // Preferences
      'preferences': 'Preferences',
      'dark_mode': 'Dark Mode',
      'dark_mode_subtitle': 'Use a darker appearance',
      'language': 'Language',
      'language_subtitle': 'Choose your preferred language',
      'select_language': 'Select Language',
      'english': 'English',
      'gujarati': 'ગુજરાતી',
      'hindi': 'हिन्दी',
      // About
      'about': 'About',
      'privacy_policy': 'Privacy Policy',
      'privacy_subtitle': 'How your data is handled',
      'app_version': 'App Version',
      'privacy_open_failed': 'Unable to Open',
      'privacy_open_failed_message':
          'Could not open Privacy Policy. Please try again.',
      // Reset progress
      'reset_progress': 'Reset Progress',
      'reset_progress_subtitle': 'Restart your level progress',
      'reset_progress_question': 'Reset Progress?',
      'reset_progress_message':
          'This will reset all game modes to Level 1. Your sound, vibration, and other settings will remain unchanged.',
      'progress_reset': 'Progress Reset',
      'progress_reset_message': 'All game modes have been reset to Level 1.',
      'reset_failed': 'Reset Failed',
      'reset_failed_message': 'Could not reset progress. Please try again.',
      'cancel': 'Cancel',
      'reset': 'Reset',

      // ───────── 7. EXIT DIALOG ─────────
      'exit_dialog_title': 'Exit Arrow Escape?',
      'exit_dialog_message': 'Are you sure you want to leave the game?',
      'exit_dialog_cancel': 'Cancel',
      'exit_dialog_confirm': 'Exit',
    },

    // ════════════════════════════════════════════════════════════
    //  GUJARATI
    // ════════════════════════════════════════════════════════════
    'gu_IN': {
      // ───────── 1. ONBOARDING ─────────
      // Language pick
      'choose_language': 'તમારી ભાષા પસંદ કરો',
      'choose_language_subtitle': 'તમે આ પછીથી સેટિંગ્સમાં બદલી શકો છો.',
      // Common
      'onb_tagline': 'વિચારો  •  ટ્રેસ કરો  •  બચો',
      'game_feature': 'ગેમ ફીચર',
      'what_you_get': 'તમને શું મળશે',
      // Slide 1
      'onb1_title': 'બચતા પહેલાં\nવિચારો.',
      'onb1_subtitle':
          'દરેક એરો ધ્યાનથી જુઓ, સાચી દિશા શોધો અને સમજદારીભરી ચાલથી બોર્ડ સાફ કરો.',
      'onb1_label': 'સ્માર્ટ પઝલ',
      'onb1_badge': 'બ્રેન પાવર',
      'onb1_feature_title': 'દરેક ચાલ મહત્વની છે',
      'onb1_feature_desc': 'ટૅપ કરતા પહેલાં તમારો રસ્તો નક્કી કરો.',
      'onb1_h1': 'અનોખા પઝલ લેઆઉટ',
      'onb1_h2': 'વ્યૂહાત્મક એરો ચાલ',
      'onb1_h3': 'મગજને કસરત આપતા પડકારો',
      // Slide 2
      'onb2_title': 'ઘડિયાળ સામે\nદોડો.',
      'onb2_subtitle':
          'ટાઇમરને હરાવો, ઝડપી નિર્ણય લો અને તમારી પઝલ ઉકેલવાની ઝડપ સાબિત કરો.',
      'onb2_label': 'ટાઇમ ચેલેન્જ',
      'onb2_badge': 'સ્પીડ મોડ',
      'onb2_feature_title': 'દરેક સેકન્ડ મહત્વની છે',
      'onb2_feature_desc': 'ઝડપથી વિચારો અને સમય પૂરો થાય તે પહેલાં બચી નીકળો.',
      'onb2_h1': 'સમય આધારિત પડકારો',
      'onb2_h2': 'ઝડપી નિર્ણય લેવો',
      'onb2_h3': 'તમારું શ્રેષ્ઠ પ્રદર્શન તોડો',
      // Slide 3
      'onb3_title': 'દરેક પડકારમાં\nમાસ્ટર બનો.',
      'onb3_subtitle':
          'નવા લેવલ અનલૉક કરો, ઇનામ મેળવો અને એરો એસ્કેપના સર્વશ્રેષ્ઠ માસ્ટર બનો.',
      'onb3_label': 'અનલૉક અને ઇનામ',
      'onb3_badge': 'લેવલ અપ',
      'onb3_feature_title': 'તમારી સફર રાહ જુએ છે',
      'onb3_feature_desc': 'લેવલ પૂર્ણ કરો અને રોમાંચક ઇનામ મેળવો.',
      'onb3_h1': 'નવા પડકારો અનલૉક કરો',
      'onb3_h2': 'સિક્કા અને બોનસ મેળવો',
      'onb3_h3': 'તમારી પ્રગતિ જુઓ',
      // Buttons
      'onb_ready': 'તૈયાર',
      'onb_next': 'આગળ',
      'onb_lets_play': 'ચાલો રમીએ',
      'onb_continue': 'ચાલુ રાખો',

      // ───────── 2. INTRO / MODE SELECTION ─────────
      // Header
      'app_name': 'એરો એસ્કેપ',
      'app_tagline': 'વિચારો • ટ્રેસ કરો • બચો',
      'intro_heading': 'આજે તમે કેવી રીતે\nરમવા માંગો છો?',
      'intro_subheading':
          'મોડ જોવા માટે સ્વાઇપ કરો. તમારી પ્રગતિ દરેક મોડ માટે અલગ સેવ થાય છે.',
      // Taglines
      'tagline_normal': 'તમારી રીતે રમો',
      'tagline_timed': 'સમય સામે દોડ',
      'tagline_speed': 'પૂરી તાકાતથી',
      // Subtitles
      'subtitle_normal':
          'શાંતિથી મેઝ વાંચો અને સાચો રસ્તો શોધો. કોઈ ટાઇમર નહીં — માત્ર સમજદારીભરી ચાલ અને લાઇફ સિસ્ટમ.',
      'subtitle_timed':
          'દરેક લેવલ સમય સામેની દોડ છે. ઝડપથી યોજના બનાવો, સતર્ક રહો અને ઘડિયાળને હરાવો.',
      'subtitle_speed':
          'તમારું સેશન પૂરું થાય તે પહેલાં શક્ય તેટલા પઝલ ઉકેલો. અંતહીન બોર્ડ — તમારો રેકોર્ડ તોડો.',
      // Details
      'detail_lives': '@count લાઇફ',
      'detail_time_limit': 'દરેક લેવલ માટે સમય મર્યાદા',
      'detail_seconds': '@count સેકન્ડ',
      // Features
      'feature_no_timer': 'ટાઇમર નથી',
      'feature_lives_system': 'લાઇફ સિસ્ટમ',
      'feature_relaxed_pace': 'શાંત ગતિ',
      'feature_countdown': 'કાઉન્ટડાઉન',
      'feature_quick_decisions': 'ઝડપી નિર્ણય',
      'feature_beat_clock': 'ઘડિયાળને હરાવો',
      'feature_one_session': 'એક સેશન',
      'feature_endless_puzzles': 'અંતહીન પઝલ',
      'feature_beat_record': 'રેકોર્ડ તોડો',
      // Buttons / state
      'cta_start_playing': 'રમવાનું શરૂ કરો',
      'cta_start_challenge': 'ચેલેન્જ શરૂ કરો',
      'cta_start_speed_run': 'સ્પીડ રન શરૂ કરો',
      'continue_level': 'લેવલ @level ચાલુ રાખો',
      'selected': 'પસંદ કર્યું',
      'select': 'પસંદ કરો',
      // Progress
      'your_progress': 'તમારી પ્રગતિ',
      'cleared_count': '@count પૂર્ણ',
      'stars_earned': '@count સ્ટાર મળ્યા',
      'level_to_milestone_one': 'માઇલસ્ટોન @milestone સુધી @count લેવલ',
      'level_to_milestone_other': 'માઇલસ્ટોન @milestone સુધી @count લેવલ',

      // ───────── 3. LEVEL JOURNEY ─────────
      'level_journey': 'લેવલ સફર',
      'your_adventure': 'તમારું સાહસ',
      'levels_completed': '@count લેવલ પૂર્ણ',
      'completed_count': '@count પૂર્ણ',
      'stars_count': '@count સ્ટાર',
      'level_number': 'લેવલ @level',
      'unlock_more_levels': 'આગળના લેવલ અનલૉક કરવા માટે વધુ લેવલ પૂર્ણ કરો!',
      'current': 'વર્તમાન',
      'completed': 'પૂર્ણ',
      'level': 'લેવલ',
      'not_unlocked': 'અનલૉક નથી',
      'level_locked': 'લેવલ લૉક છે',
      'level_locked_message': 'આ લેવલ અનલૉક કરવા માટે પહેલાના લેવલ પૂર્ણ કરો.',

      // ───────── 4. GAME SCREEN ─────────
      // HUD
      'ad_badge': 'જાહેરાત',
      'level_title': 'લેવલ @level',
      'arrows': 'એરો',
      'arrows_left': '@count બાકી',
      // Combo texts
      'combo_incredible': 'અવિશ્વસનીય!',
      'combo_brilliant': 'શાનદાર!',
      'combo_awesome': 'જબરદસ્ત!',
      'combo_excellent': 'ઉત્કૃષ્ટ!',
      'combo_great': 'બહુ સરસ!',
      'combo_cool': 'સરસ!',
      'combo_streak': 'કોમ્બો સ્ટ્રીક',
      'perfect_move': 'પરફેક્ટ ચાલ',
      // Pop-ups
      'pop_halfway': 'અડધે પહોંચ્યા!',
      'pop_halfway_label': '50% પૂર્ણ',
      'pop_almost': 'લગભગ પહોંચી ગયા!',
      'pop_left': '@count બાકી',
      'pop_hint': 'હિન્ટ',
      'pop_oops': 'અરે!',
      'pop_wrong_move': 'ખોટી ચાલ',
      'pop_master': 'માસ્ટર!',
      'pop_bonus_clears': '+@count બોનસ ક્લિયર',
      // Ad / restart dialogs
      'ad_not_ready': 'જાહેરાત તૈયાર નથી',
      'ad_not_ready_message': 'કૃપા કરીને થોડીવાર પછી ફરી પ્રયાસ કરો.',
      'no_restarts_left': 'રીસ્ટાર્ટ બાકી નથી',
      'no_restarts_message': 'તમે તમારા બધા રીસ્ટાર્ટ વાપરી લીધા છે.',
      // Tutorial showcase
      'showcase_progress_desc':
          'કેટલા એરો બાકી છે તે જુઓ, સાથે તમારા હૃદય અથવા ટાઇમર.',
      'restart': 'રીસ્ટાર્ટ',
      'showcase_restart_desc':
          'લેવલ ફરીથી શરૂ કરો. વધુ રીસ્ટાર્ટ માટે જાહેરાત જુઓ.',
      'hint': 'હિન્ટ',
      'showcase_hint_desc':
          'અટકી ગયા? સુરક્ષિત રીતે ટૅપ કરી શકાય તેવો એરો હાઇલાઇટ કરે છે.',
      'grid': 'ગ્રિડ',
      'showcase_grid_desc': 'ગ્રિડ લાઇન બતાવો અથવા છુપાવો.',
      'zoom': 'ઝૂમ',
      'showcase_zoom_desc': 'મોટા બોર્ડ પર ઝૂમ ઇન અથવા આઉટ કરો.',
      'skip': 'છોડો',
      'next': 'આગળ',
      'got_it': 'સમજાઈ ગયું',

      // ───────── 5. RESULT DIALOG ─────────
      // Titles
      'result_level_cleared': 'લેવલ પૂર્ણ!',
      'result_times_up': 'સમય પૂરો!',
      'result_limit_reached': 'મર્યાદા પૂરી',
      'result_out_of_lives': 'લાઇફ પૂરી થઈ',
      // Messages
      'result_msg_won': 'સરસ કામ. આગળના માટે તૈયાર છો?',
      'result_msg_time':
          'તમે પૂર્ણ કરો તે પહેલાં ટાઇમર પૂરું થઈ ગયું. ફરી પ્રયાસ કરો!',
      'result_msg_limit': 'તમે @count ખોટી ચાલ ચાલી. ફરી પ્રયાસ કરો!',
      'result_msg_limit_default': 'ઘણી ખોટી ચાલ. ફરી પ્રયાસ કરો!',
      'result_msg_lives':
          'તે તમારું છેલ્લું હૃદય હતું. શરૂઆતથી ફરી પ્રયાસ કરો.',
      // Buttons
      'next_level': 'આગળનું લેવલ',
      'try_again': 'ફરી પ્રયાસ કરો',
      'play_again': 'ફરી રમો',
      'start_over': 'ફરી શરૂ કરો',
      'watch_ad_continue': 'જાહેરાત જુઓ અને ચાલુ રાખો',
      // Rewards
      'new_best_time': 'નવો શ્રેષ્ઠ સમય!',
      'level_reward': 'લેવલ ઇનામ',
      'coins_earned': '+@count સિક્કા',
      'balance': 'બેલેન્સ',
      'bonus_claimed': 'બોનસ મળી ગયું!',

      // ───────── 6. SETTINGS ─────────
      // Header
      'settings': 'સેટિંગ્સ',
      'customize_experience': 'તમારા ગેમ અનુભવને કસ્ટમાઇઝ કરો',
      // Gameplay
      'gameplay': 'ગેમપ્લે',
      'sound_effects': 'સાઉન્ડ ઇફેક્ટ્સ',
      'sound_effects_subtitle': 'ગેમ દરમિયાન અવાજો',
      'system_tap_sound': 'ટૅપ સાઉન્ડ',
      'system_tap_subtitle': 'ટૅપ કરતી વખતે ક્લિક અવાજ',
      'vibration': 'વાઇબ્રેશન',
      'vibration_subtitle': 'ચાલ દરમિયાન હેપ્ટિક પ્રતિસાદ',
      'default_game_mode': 'ડિફૉલ્ટ ગેમ મોડ',
      'normal_mode': 'નોર્મલ મોડ',
      'timed_challenge': 'ટાઇમ્ડ ચેલેન્જ',
      'speed_run': 'સ્પીડ રન',
      // Preferences
      'preferences': 'પસંદગીઓ',
      'dark_mode': 'ડાર્ક મોડ',
      'dark_mode_subtitle': 'ઘેરો દેખાવ વાપરો',
      'language': 'ભાષા',
      'language_subtitle': 'તમારી પસંદગીની ભાષા પસંદ કરો',
      'select_language': 'ભાષા પસંદ કરો',
      'english': 'English',
      'gujarati': 'ગુજરાતી',
      'hindi': 'हिन्दी',
      // About
      'about': 'વિશે',
      'privacy_policy': 'પ્રાઇવસી પોલિસી',
      'privacy_subtitle': 'તમારો ડેટા કેવી રીતે હેન્ડલ થાય છે',
      'app_version': 'એપ વર્ઝન',
      'privacy_open_failed': 'ખોલી શકાયું નથી',
      'privacy_open_failed_message':
          'પ્રાઇવસી પોલિસી ખોલી શકાઈ નથી. ફરી પ્રયાસ કરો.',
      // Reset progress
      'reset_progress': 'પ્રગતિ રીસેટ કરો',
      'reset_progress_subtitle': 'તમારી લેવલ પ્રગતિ ફરી શરૂ કરો',
      'reset_progress_question': 'પ્રગતિ રીસેટ કરવી છે?',
      'reset_progress_message':
          'આ બધા ગેમ મોડને લેવલ 1 પર રીસેટ કરશે. તમારા સાઉન્ડ, વાઇબ્રેશન અને અન્ય સેટિંગ્સ બદલાશે નહીં.',
      'progress_reset': 'પ્રગતિ રીસેટ થઈ',
      'progress_reset_message': 'બધા ગેમ મોડ લેવલ 1 પર રીસેટ થયા છે.',
      'reset_failed': 'રીસેટ નિષ્ફળ',
      'reset_failed_message': 'પ્રગતિ રીસેટ થઈ શકી નથી. ફરી પ્રયાસ કરો.',
      'cancel': 'રદ કરો',
      'reset': 'રીસેટ',

      // ───────── 7. EXIT DIALOG ─────────
      'exit_dialog_title': 'એરો એસ્કેપમાંથી બહાર નીકળો?',
      'exit_dialog_message': 'શું તમે ખરેખર ગેમ છોડવા માંગો છો?',
      'exit_dialog_cancel': 'રદ કરો',
      'exit_dialog_confirm': 'બહાર નીકળો',
    },

    // ════════════════════════════════════════════════════════════
    //  HINDI
    // ════════════════════════════════════════════════════════════
    'hi_IN': {
      // ───────── 1. ONBOARDING ─────────
      // Language pick
      'choose_language': 'अपनी भाषा चुनें',
      'choose_language_subtitle': 'आप इसे बाद में सेटिंग्स में बदल सकते हैं।',
      // Common
      'onb_tagline': 'सोचो  •  ट्रेस करो  •  बच निकलो',
      'game_feature': 'गेम फीचर',
      'what_you_get': 'आपको क्या मिलेगा',
      // Slide 1
      'onb1_title': 'बचने से पहले\nसोचो।',
      'onb1_subtitle':
          'हर एरो को ध्यान से देखें, सही दिशा खोजें और समझदारी भरी चालों से बोर्ड साफ करें।',
      'onb1_label': 'स्मार्ट पज़ल',
      'onb1_badge': 'ब्रेन पावर',
      'onb1_feature_title': 'हर चाल मायने रखती है',
      'onb1_feature_desc': 'टैप करने से पहले अपना रास्ता सोचें।',
      'onb1_h1': 'अनोखे पज़ल लेआउट',
      'onb1_h2': 'रणनीतिक एरो चालें',
      'onb1_h3': 'दिमाग की कसरत वाली चुनौतियाँ',
      // Slide 2
      'onb2_title': 'घड़ी से\nमुकाबला करो।',
      'onb2_subtitle':
          'टाइमर को हराएँ, तेज़ फैसले लें और अपनी पज़ल सुलझाने की रफ़्तार साबित करें।',
      'onb2_label': 'टाइम चैलेंज',
      'onb2_badge': 'स्पीड मोड',
      'onb2_feature_title': 'हर सेकंड कीमती है',
      'onb2_feature_desc': 'तेज़ सोचें और समय खत्म होने से पहले बच निकलें।',
      'onb2_h1': 'समय आधारित चुनौतियाँ',
      'onb2_h2': 'तेज़ फैसले लेना',
      'onb2_h3': 'अपना सर्वश्रेष्ठ प्रदर्शन तोड़ें',
      // Slide 3
      'onb3_title': 'हर चुनौती में\nमास्टर बनो।',
      'onb3_subtitle':
          'नए लेवल अनलॉक करें, इनाम पाएँ और एरो एस्केप के सबसे बड़े मास्टर बनें।',
      'onb3_label': 'अनलॉक और इनाम',
      'onb3_badge': 'लेवल अप',
      'onb3_feature_title': 'आपकी यात्रा इंतज़ार कर रही है',
      'onb3_feature_desc': 'लेवल पूरे करें और शानदार इनाम पाएँ।',
      'onb3_h1': 'नई चुनौतियाँ अनलॉक करें',
      'onb3_h2': 'सिक्के और बोनस कमाएँ',
      'onb3_h3': 'अपनी प्रगति देखें',
      // Buttons
      'onb_ready': 'तैयार',
      'onb_next': 'आगे',
      'onb_lets_play': 'चलो खेलें',
      'onb_continue': 'जारी रखें',

      // ───────── 2. INTRO / MODE SELECTION ─────────
      // Header
      'app_name': 'एरो एस्केप',
      'app_tagline': 'सोचो • ट्रेस करो • बच निकलो',
      'intro_heading': 'आज आप कैसे\nखेलना चाहते हैं?',
      'intro_subheading':
          'मोड देखने के लिए स्वाइप करें। आपकी प्रगति हर मोड के लिए अलग सेव होती है।',
      // Taglines
      'tagline_normal': 'अपने अंदाज़ में खेलें',
      'tagline_timed': 'घड़ी से मुकाबला',
      'tagline_speed': 'पूरे जोश से',
      // Subtitles
      'subtitle_normal':
          'आराम से मेज़ पढ़ें और सही रास्ता खोजें। कोई टाइमर नहीं — बस समझदारी भरी चालें और लाइफ सिस्टम।',
      'subtitle_timed':
          'हर लेवल समय के खिलाफ दौड़ है। जल्दी योजना बनाएँ, सतर्क रहें और घड़ी को हराएँ।',
      'subtitle_speed':
          'सेशन खत्म होने से पहले ज़्यादा से ज़्यादा पज़ल हल करें। अंतहीन बोर्ड — अपना रिकॉर्ड तोड़ें।',
      // Details
      'detail_lives': '@count लाइफ',
      'detail_time_limit': 'हर लेवल के लिए समय सीमा',
      'detail_seconds': '@count सेकंड',
      // Features
      'feature_no_timer': 'कोई टाइमर नहीं',
      'feature_lives_system': 'लाइफ सिस्टम',
      'feature_relaxed_pace': 'आराम की गति',
      'feature_countdown': 'काउंटडाउन',
      'feature_quick_decisions': 'तेज़ फैसले',
      'feature_beat_clock': 'घड़ी को हराएँ',
      'feature_one_session': 'एक सेशन',
      'feature_endless_puzzles': 'अंतहीन पज़ल',
      'feature_beat_record': 'रिकॉर्ड तोड़ें',
      // Buttons / state
      'cta_start_playing': 'खेलना शुरू करें',
      'cta_start_challenge': 'चैलेंज शुरू करें',
      'cta_start_speed_run': 'स्पीड रन शुरू करें',
      'continue_level': 'लेवल @level जारी रखें',
      'selected': 'चुना गया',
      'select': 'चुनें',
      // Progress
      'your_progress': 'आपकी प्रगति',
      'cleared_count': '@count पूरे',
      'stars_earned': '@count स्टार मिले',
      'level_to_milestone_one': 'माइलस्टोन @milestone तक @count लेवल',
      'level_to_milestone_other': 'माइलस्टोन @milestone तक @count लेवल',

      // ───────── 3. LEVEL JOURNEY ─────────
      'level_journey': 'लेवल यात्रा',
      'your_adventure': 'आपका रोमांच',
      'levels_completed': '@count लेवल पूरे हुए',
      'completed_count': '@count पूरे हुए',
      'stars_count': '@count स्टार',
      'level_number': 'लेवल @level',
      'unlock_more_levels': 'अगले लेवल अनलॉक करने के लिए और लेवल पूरे करें!',
      'current': 'वर्तमान',
      'completed': 'पूरा हुआ',
      'level': 'लेवल',
      'not_unlocked': 'अनलॉक नहीं',
      'level_locked': 'लेवल लॉक है',
      'level_locked_message':
          'इस लेवल को अनलॉक करने के लिए पिछले लेवल पूरे करें।',

      // ───────── 4. GAME SCREEN ─────────
      // HUD
      'ad_badge': 'विज्ञापन',
      'level_title': 'लेवल @level',
      'arrows': 'एरो',
      'arrows_left': '@count बचे',
      // Combo texts
      'combo_incredible': 'अविश्वसनीय!',
      'combo_brilliant': 'शानदार!',
      'combo_awesome': 'ज़बरदस्त!',
      'combo_excellent': 'उत्कृष्ट!',
      'combo_great': 'बहुत बढ़िया!',
      'combo_cool': 'बढ़िया!',
      'combo_streak': 'कॉम्बो स्ट्रीक',
      'perfect_move': 'परफेक्ट चाल',
      // Pop-ups
      'pop_halfway': 'आधा रास्ता पूरा!',
      'pop_halfway_label': '50% पूरा',
      'pop_almost': 'लगभग पहुँच गए!',
      'pop_left': '@count बचे',
      'pop_hint': 'हिंट',
      'pop_oops': 'अरे!',
      'pop_wrong_move': 'गलत चाल',
      'pop_master': 'मास्टर!',
      'pop_bonus_clears': '+@count बोनस क्लियर',
      // Ad / restart dialogs
      'ad_not_ready': 'विज्ञापन तैयार नहीं है',
      'ad_not_ready_message': 'कृपया थोड़ी देर बाद फिर कोशिश करें।',
      'no_restarts_left': 'कोई रीस्टार्ट नहीं बचा',
      'no_restarts_message': 'आपने अपने सभी रीस्टार्ट इस्तेमाल कर लिए हैं।',
      // Tutorial showcase
      'showcase_progress_desc':
          'देखें कितने एरो बचे हैं, साथ में आपके दिल या टाइमर।',
      'restart': 'रीस्टार्ट',
      'showcase_restart_desc':
          'लेवल दोबारा शुरू करें। और रीस्टार्ट के लिए विज्ञापन देखें।',
      'hint': 'हिंट',
      'showcase_hint_desc':
          'अटक गए? ऐसा एरो हाइलाइट करता है जिसे आप सुरक्षित रूप से टैप कर सकते हैं।',
      'grid': 'ग्रिड',
      'showcase_grid_desc': 'ग्रिड लाइनें दिखाएँ या छिपाएँ।',
      'zoom': 'ज़ूम',
      'showcase_zoom_desc': 'बड़े बोर्ड पर ज़ूम इन या आउट करें।',
      'skip': 'छोड़ें',
      'next': 'आगे',
      'got_it': 'समझ गया',

      // ───────── 5. RESULT DIALOG ─────────
      // Titles
      'result_level_cleared': 'लेवल पूरा हुआ!',
      'result_times_up': 'समय समाप्त!',
      'result_limit_reached': 'सीमा पूरी हुई',
      'result_out_of_lives': 'लाइफ खत्म',
      // Messages
      'result_msg_won': 'बढ़िया काम। अगले के लिए तैयार हैं?',
      'result_msg_time':
          'आपके पूरा करने से पहले टाइमर खत्म हो गया। फिर कोशिश करें!',
      'result_msg_limit': 'आपने @count गलत चालें चलीं। फिर कोशिश करें!',
      'result_msg_limit_default': 'बहुत ज़्यादा गलत चालें। फिर कोशिश करें!',
      'result_msg_lives': 'वह आपका आखिरी दिल था। शुरू से फिर कोशिश करें।',
      // Buttons
      'next_level': 'अगला लेवल',
      'try_again': 'फिर कोशिश करें',
      'play_again': 'फिर खेलें',
      'start_over': 'फिर से शुरू करें',
      'watch_ad_continue': 'विज्ञापन देखें और जारी रखें',
      // Rewards
      'new_best_time': 'नया सर्वश्रेष्ठ समय!',
      'level_reward': 'लेवल इनाम',
      'coins_earned': '+@count सिक्के',
      'balance': 'बैलेंस',
      'bonus_claimed': 'बोनस मिल गया!',

      // ───────── 6. SETTINGS ─────────
      // Header
      'settings': 'सेटिंग्स',
      'customize_experience': 'अपने गेम अनुभव को कस्टमाइज़ करें',
      // Gameplay
      'gameplay': 'गेमप्ले',
      'sound_effects': 'साउंड इफेक्ट्स',
      'sound_effects_subtitle': 'गेम के दौरान आवाज़ें',
      'system_tap_sound': 'टैप साउंड',
      'system_tap_subtitle': 'टैप करने पर क्लिक की आवाज़',
      'vibration': 'वाइब्रेशन',
      'vibration_subtitle': 'चाल पर हैप्टिक फीडबैक',
      'default_game_mode': 'डिफ़ॉल्ट गेम मोड',
      'normal_mode': 'नॉर्मल मोड',
      'timed_challenge': 'टाइम्ड चैलेंज',
      'speed_run': 'स्पीड रन',
      // Preferences
      'preferences': 'प्राथमिकताएँ',
      'dark_mode': 'डार्क मोड',
      'dark_mode_subtitle': 'गहरा रूप इस्तेमाल करें',
      'language': 'भाषा',
      'language_subtitle': 'अपनी पसंदीदा भाषा चुनें',
      'select_language': 'भाषा चुनें',
      'english': 'English',
      'gujarati': 'ગુજરાતી',
      'hindi': 'हिन्दी',
      // About
      'about': 'ऐप के बारे में',
      'privacy_policy': 'प्राइवेसी पॉलिसी',
      'privacy_subtitle': 'आपका डेटा कैसे संभाला जाता है',
      'app_version': 'ऐप वर्ज़न',
      'privacy_open_failed': 'खोल नहीं सके',
      'privacy_open_failed_message':
          'प्राइवेसी पॉलिसी नहीं खुल सकी। कृपया फिर कोशिश करें।',
      // Reset progress
      'reset_progress': 'प्रगति रीसेट करें',
      'reset_progress_subtitle': 'अपनी लेवल प्रगति फिर से शुरू करें',
      'reset_progress_question': 'प्रगति रीसेट करें?',
      'reset_progress_message':
          'इससे सभी गेम मोड लेवल 1 पर रीसेट हो जाएंगे। आपकी साउंड, वाइब्रेशन और अन्य सेटिंग्स वैसी ही रहेंगी।',
      'progress_reset': 'प्रगति रीसेट हुई',
      'progress_reset_message': 'सभी गेम मोड लेवल 1 पर रीसेट हो गए हैं।',
      'reset_failed': 'रीसेट विफल',
      'reset_failed_message': 'प्रगति रीसेट नहीं हो सकी। कृपया फिर कोशिश करें।',
      'cancel': 'रद्द करें',
      'reset': 'रीसेट',

      // ───────── 7. EXIT DIALOG ─────────
      // (fixed: previously written in Gujarati)
      'exit_dialog_title': 'एरो एस्केप से बाहर निकलें?',
      'exit_dialog_message': 'क्या आप सच में गेम छोड़ना चाहते हैं?',
      'exit_dialog_cancel': 'रद्द करें',
      'exit_dialog_confirm': 'बाहर निकलें',
    },
  };
}
