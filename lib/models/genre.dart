import 'package:flutter/material.dart';

class MusicGenre {
  final String id;
  final String name;
  final String subtitle;
  final IconData icon;
  final List<Color> gradient;
  final String searchQuery;
  final List<String> subcategories;

  const MusicGenre({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    required this.searchQuery,
    this.subcategories = const [],
  });

  static const List<MusicGenre> allGenres = [
    MusicGenre(
      id: 'classical_ragas',
      name: 'Classical Ragas & Sitar',
      subtitle: 'Pt. Hariprasad Chaurasia, Ravi Shankar, Zakir Hussain',
      icon: Icons.graphic_eq_rounded,
      gradient: [Color(0xFF78350F), Color(0xFF451A03)],
      searchQuery: 'Hariprasad Chaurasia Ravi Shankar Classical',
      subcategories: ['All', 'Hariprasad Chaurasia Flute', 'Pandit Ravi Shankar Sitar', 'Zakir Hussain Tabla', 'Bismillah Khan Shehnai', 'Pandit Bhimsen Joshi', 'Ustad Rashid Khan Classical'],
    ),
    MusicGenre(
      id: 'ghazals',
      name: 'Soulful Ghazals & Mehfil',
      subtitle: 'Jagjit Singh, Mehdi Hassan, Ghulam Ali, Pankaj Udhas',
      icon: Icons.auto_stories_rounded,
      gradient: [Color(0xFF581C87), Color(0xFF3B0764)],
      searchQuery: 'Jagjit Singh Ghazals Best',
      subcategories: ['All', 'Jagjit Singh', 'Mehdi Hassan', 'Ghulam Ali', 'Pankaj Udhas', 'Live Mehfil', 'Shayari Classics'],
    ),
    MusicGenre(
      id: 'golden_bollywood',
      name: 'Golden Era Evergreens',
      subtitle: 'Kishore Kumar, Lata Mangeshkar, Mohd Rafi, R.D. Burman',
      icon: Icons.radio_rounded,
      gradient: [Color(0xFF92400E), Color(0xFF713F12)],
      searchQuery: 'Kishore Kumar Lata Mangeshkar Classics',
      subcategories: ['All', 'Kishore Kumar', 'Lata Mangeshkar', 'Mohammed Rafi', 'R.D. Burman', 'Mukesh', 'Asha Bhosle', '90s Melodies'],
    ),
    MusicGenre(
      id: 'bhakti_devotional',
      name: 'Devotional & Spiritual',
      subtitle: 'Shiv Tandav, Hanuman Chalisa, Krishna Bhajans, Mantras',
      icon: Icons.self_improvement_rounded,
      gradient: [Color(0xFFC2410C), Color(0xFF7C2D12)],
      searchQuery: 'Shiv Tandav Hanuman Chalisa Bhakti',
      subcategories: ['All', 'Shiv Aradhana', 'Hanuman Chalisa', 'Krishna Bhajan', 'Peaceful Mantras', 'Morning Bhakti', 'Anuradha Paudwal'],
    ),
    MusicGenre(
      id: 'peaceful_piano',
      name: 'Peaceful Piano & Symphonies',
      subtitle: 'Ludovico Einaudi, Yiruma, Chopin, Hans Zimmer',
      icon: Icons.piano_rounded,
      gradient: [Color(0xFF0F766E), Color(0xFF134E4A)],
      searchQuery: 'Ludovico Einaudi Piano',
      subcategories: ['All', 'Ludovico Einaudi', 'Yiruma River Flows In You', 'Chopin Nocturne Piano', 'Hans Zimmer Time', 'Beethoven Moonlight Sonata'],
    ),
    MusicGenre(
      id: 'bollywood_romance',
      name: 'Romantic Melodies',
      subtitle: 'Arijit Singh, Shreya Ghoshal, Atif Aslam, Mohit Chauhan',
      icon: Icons.favorite_rounded,
      gradient: [Color(0xFFBE123C), Color(0xFF881337)],
      searchQuery: 'Arijit Singh Romantic Hits',
      subcategories: ['All', 'Arijit Singh', 'Shreya Ghoshal', 'Atif Aslam', 'KK', 'Mohit Chauhan', 'Midnight Romance'],
    ),
    MusicGenre(
      id: 'sufi_qawwali',
      name: 'Sufi & Mystical Qawwali',
      subtitle: 'Nusrat Fateh Ali Khan, Rahat, Abida Parveen, Kailash Kher',
      icon: Icons.spa_rounded,
      gradient: [Color(0xFF0E7490), Color(0xFF155E75)],
      searchQuery: 'Nusrat Fateh Ali Khan Sufi Qawwali',
      subcategories: ['All', 'Nusrat Fateh Ali Khan', 'Rahat Fateh Ali Khan', 'Kailash Kher', 'Abida Parveen', 'Coke Studio Classics'],
    ),
    MusicGenre(
      id: 'lofi_chill',
      name: 'Lo-Fi & Midnight Chill',
      subtitle: 'Anuv Jain, Prateek Kuhad, Zaeden, When Chai Met Toast',
      icon: Icons.nightlight_round,
      gradient: [Color(0xFF4338CA), Color(0xFF312E81)],
      searchQuery: 'Hindi Lofi Chill Acoustic',
      subcategories: ['All', 'Anuv Jain', 'Prateek Kuhad', 'When Chai Met Toast', 'Slowed & Reverb', 'Midnight Acoustic'],
    ),
    MusicGenre(
      id: 'global_pop',
      name: 'Global Pop & Billboard',
      subtitle: 'The Weeknd, Ed Sheeran, Taylor Swift, Coldplay',
      icon: Icons.public_rounded,
      gradient: [Color(0xFF1D4ED8), Color(0xFF1E3A8A)],
      searchQuery: 'Global Pop Top Hits',
      subcategories: ['All', 'Pop Hits', 'Coldplay', 'The Weeknd', 'Taylor Swift', 'Acoustic Pop', 'R&B Chill'],
    ),
    MusicGenre(
      id: 'punjabi_folk',
      name: 'Punjabi & Folk',
      subtitle: 'Diljit Dosanjh, Gurdas Maan, Amrinder Gill, Folk',
      icon: Icons.local_fire_department_rounded,
      gradient: [Color(0xFFB45309), Color(0xFF78350F)],
      searchQuery: 'Punjabi Folk Melody Diljit',
      subcategories: ['All', 'Diljit Dosanjh', 'Gurdas Maan', 'Amrinder Gill', 'Karan Aujla', 'Folk Classics', 'Bhangra Hits'],
    ),
    MusicGenre(
      id: 'indie_alt',
      name: 'Indian Indie & Alt',
      subtitle: 'The Local Train, Yellow Diary, Chaar Diwaari',
      icon: Icons.music_note_rounded,
      gradient: [Color(0xFF6D28D9), Color(0xFF4C1D95)],
      searchQuery: 'Indian Indie Rock Pop',
      subcategories: ['All', 'The Local Train', 'Yellow Diary', 'Chaar Diwaari', 'Dream Pop'],
    ),
    MusicGenre(
      id: 'hiphop_urban',
      name: 'Hip-Hop & Urban Beats',
      subtitle: 'DIVINE, Seedhe Maut, KR\$NA, Raftaar',
      icon: Icons.mic_external_on_rounded,
      gradient: [Color(0xFF831843), Color(0xFF500724)],
      searchQuery: 'Desi Hip Hop Hits',
      subcategories: ['All', 'DIVINE', 'Seedhe Maut', 'KR\$NA', 'Raftaar', 'Lyrical Rap', 'Trap & Drill'],
    ),
    MusicGenre(
      id: 'gym_workout',
      name: 'Workout & High BPM Drive',
      subtitle: 'Energetic beats, electronic & high tempo motivation',
      icon: Icons.fitness_center_rounded,
      gradient: [Color(0xFFB91C1C), Color(0xFF7F1D1D)],
      searchQuery: 'Workout Gym High Energy Motivation',
      subcategories: ['All', 'Electronic Energy', 'High BPM', 'Aggressive Beats', 'Phonk & Bass'],
    ),
  ];
}
