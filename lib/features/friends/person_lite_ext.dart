import '../outings/models/outing_models.dart';
import '../social/shared/social_models.dart';

/// The existing Report / Block menu takes a [SocialPerson]; friend rows carry the contract [PersonLite].
extension PersonLiteSocial on PersonLite {
  SocialPerson get social => SocialPerson(userId: userId, name: name, username: username, photoUrl: photoUrl, initial: initial, homeCity: homeCity, level: level);
}
