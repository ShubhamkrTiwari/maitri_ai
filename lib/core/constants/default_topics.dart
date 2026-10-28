class DefaultTopicItem {
  final String id;
  final String name;
  final String icon;

  const DefaultTopicItem({required this.id, required this.name, required this.icon});
}

class DefaultTopics {
  static const List<DefaultTopicItem> list = [
    DefaultTopicItem(id: 'breakup_healing', name: 'Breakup & Healing', icon: '💔'),
    DefaultTopicItem(id: 'relationships', name: 'Relationships & Love', icon: '❤️'),
    DefaultTopicItem(id: 'mental_wellness', name: 'Mental Wellness', icon: '🧘'),
    DefaultTopicItem(id: 'self_growth', name: 'Self Growth & Confidence', icon: '🌱'),
    DefaultTopicItem(id: 'career', name: 'Career & Purpose', icon: '💼'),
    DefaultTopicItem(id: 'fitness', name: 'Fitness & Energy', icon: '🏋️'),
    DefaultTopicItem(id: 'studies', name: 'Studies & Focus', icon: '📚'),
    DefaultTopicItem(id: 'tech', name: 'Tech & Innovation', icon: '💻'),
    DefaultTopicItem(id: 'finance', name: 'Finance & Money', icon: '💰'),
    DefaultTopicItem(id: 'movies', name: 'Movies & Fun', icon: '🎬'),
  ];
}
