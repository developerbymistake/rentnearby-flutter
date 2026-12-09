abstract final class PhotosStrings {
  static const onboardTitle = 'Add your photos';
  static const onboardSub = 'Add at least 2 clear photos of yourself';
  static const pageTitle = 'Your photos';
  static const pageSub = 'Your first photo is your Main photo';
  static const rules = [
    'Clear real photo. Face fully visible, not covered by objects',
    'No fakes, stock or AI-generated photos',
    'No group photos or photos of other people',
  ];
  static const mainTag = 'Main photo';
  static const newTag = 'New';
  static const optional = 'Optional';
  static const uploadButton = 'Upload photos';
  static const saveButton = 'Save photos';
  static const tryAgain = 'Try again';
  static const hint = 'Add at least 2 photos';
  static const saving = 'Saving your photos...';
  static const saved = 'Photos saved';
  static const duplicate = 'That photo is already added.';
  static const overLimit = 'You can add up to 3 photos.';
  static const needTwo = 'You need at least 2 photos';
  static const tapHint = 'Tap a photo to change it, make it main or remove it';
  static const unsaved = 'Your changes are not saved yet';
  static const photosRow = 'Photos';
  static const shownNote = 'Your photos are shown on your profile.';
  static const sheetQuestion = 'What do you want to do?';
  static const changePhoto = 'Change photo';
  static const makeMain = 'Make main photo';
  static const removePhoto = 'Remove photo';
  static const cancel = 'Cancel';
  static const warnTitle = 'Change your photos?';
  static const warnBody =
      'You are changing the photos of a verified profile. Do you want to continue?';
  static const warnChange = 'Change';
  static const warnKeep = 'Keep';
  static const discardTitle = 'Discard your changes?';
  static const discardBody = 'Your photo changes are not saved yet.';
  static const discardAction = 'Discard';
  static const discardKeep = 'Keep editing';
  static const logOut = 'Log out';

  static String slot(int i) => 'Photo ${i + 1}';
  static String added(int n) => n >= 3 ? '3 photos added' : '$n of 2 added';
  static String ofThree(int n) => '$n of 3 photos';
  static String willChange(int i) => 'Photo ${i + 1} will change';
  static String rowValue(int n) => n == 1 ? '1 photo' : '$n photos';
  static String semRemove(int i) => 'Remove photo ${i + 1}';
  static String semSlot(int i, bool filled) =>
      filled ? 'Photo ${i + 1}, change' : 'Photo ${i + 1}, add';
}
