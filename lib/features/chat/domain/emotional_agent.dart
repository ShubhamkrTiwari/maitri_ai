import 'package:flutter/material.dart';

enum EmotionalAgentType {
  breakupRecovery(
    'Breakup Recovery',
    'Specialized support for heartbreak, emotional healing, and rebuilding life after breakups',
    Icons.favorite_border_rounded,
  ),
  relationshipAdvisor(
    'Relationship Advisor',
    'Empathetic guidance on love, relationship dynamics, communication, and boundaries',
    Icons.diversity_1_rounded,
  ),
  healing(
    'Emotional Healing',
    'Soothing comfort, anxiety relief, grief recovery, and self-care',
    Icons.spa_rounded,
  ),
  therapist(
    'Therapist',
    'Provides empathetic support, validation, and cognitive coping strategies',
    Icons.psychology_rounded,
  ),
  motivator(
    'Motivator',
    'Offers encouragement, positive reinforcement, and inspiring boost',
    Icons.emoji_events_rounded,
  ),
  listener(
    'Active Listener',
    'Safe space for expressing emotions without judgment',
    Icons.hearing_rounded,
  ),
  friend(
    'Caring Friend',
    'Casual, supportive, warm conversation like a best friend',
    Icons.sentiment_satisfied_rounded,
  ),
  lifeCoach(
    'Life Coach',
    'Practical goal-oriented guidance, habits, and growth strategies',
    Icons.trending_up_rounded,
  ),
  comforter(
    'Soothing Comforter',
    'Gentle words and reassuring presence during emotional distress',
    Icons.favorite_rounded,
  );

  final String displayName;
  final String description;
  final IconData icon;

  const EmotionalAgentType(this.displayName, this.description, this.icon);
}
