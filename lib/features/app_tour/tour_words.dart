import 'tour_models.dart';

/// Buttons and headings of the tour itself.
class TourWords {
  static const appTour = TourText('App Tour', 'ऐप टूर', 'ॲप टूर');
  static const subtitle = TourText(
    'Learn Every Part Of The App',
    'ऐप का हर हिस्सा सीखें',
    'ॲपचा प्रत्येक भाग शिका',
  );
  static const next = TourText('Next', 'आगे', 'पुढे');
  static const back = TourText('Back', 'पीछे', 'मागे');
  static const finish = TourText('Finish', 'समाप्त', 'पूर्ण');
  static const skip = TourText('Skip', 'छोड़ें', 'वगळा');
  static const later = TourText('Later', 'बाद में', 'नंतर');
  static const start = TourText('Start Tour', 'टूर शुरू करें', 'टूर सुरू करा');
  static const showMe = TourText('Show Me', 'दिखाएं', 'दाखवा');
  static const seen = TourText('Seen', 'देखा', 'पाहिले');
  static const steps = TourText('Steps', 'चरण', 'पायऱ्या');
  static const toursDone = TourText('Tours Seen', 'टूर देखे', 'टूर पाहिले');
  static const help = TourText(
    'Show Tour Of This Page',
    'इस पेज का टूर दिखाएं',
    'या पेजचा टूर दाखवा',
  );
  static const welcomeTitle = TourText(
    'Shall We Show You Around?',
    'क्या हम आपको ऐप दिखाएं?',
    'आम्ही तुम्हाला ॲप दाखवू का?',
  );
  static const welcomeBody = TourText(
    'A short tour shows you what each button does. Nothing is saved or changed while you watch.',
    'एक छोटा टूर दिखाएगा कि हर बटन क्या करता है। देखते समय कुछ भी सेव या बदला नहीं जाता।',
    'एक छोटा टूर प्रत्येक बटण काय करते ते दाखवेल. पाहताना काहीही सेव्ह होत नाही किंवा बदलत नाही.',
  );
  static const what = TourText('What Is This?', 'यह क्या है?', 'हे काय आहे?');
  static const skipPart = TourText(
    'Skip This Part',
    'यह हिस्सा छोड़ें',
    'हा भाग वगळा',
  );
  static const mustFill = TourText(
    'This box must be filled.',
    'यह खाना भरना जरूरी है।',
    'हा रकाना भरणे आवश्यक आहे.',
  );
  static const lineTitle = TourText(
    'One Line Of The List',
    'सूची की एक लाइन',
    'यादीची एक ओळ',
  );
  static const line = TourText(
    'Each line is one entry. Press a line to open it or to choose it.',
    'हर लाइन एक एंट्री है। खोलने या चुनने के लिए लाइन दबाएं।',
    'प्रत्येक ओळ एक नोंद आहे. उघडण्यासाठी किंवा निवडण्यासाठी ओळ दाबा.',
  );
  static const switchesTitle = TourText(
    'Switches In The List',
    'सूची के स्विच',
    'यादीतील स्विच',
  );
  static const switches = TourText(
    'Each line has a switch. On means it is shown or used. Off means it is not.',
    'हर लाइन में एक स्विच है। चालू यानी दिखेगा या काम आएगा। बंद यानी नहीं।',
    'प्रत्येक ओळीत एक स्विच आहे. चालू म्हणजे दिसेल किंवा वापरले जाईल. बंद म्हणजे नाही.',
  );
  static const switchOne = TourText(
    'Press to switch it on or off: {}.',
    'चालू या बंद करने के लिए दबाएं: {}।',
    'चालू किंवा बंद करण्यासाठी दाबा: {}.',
  );
  static const write = TourText(
    'Press here and write: {}.',
    'यहां दबाएं और लिखें: {}।',
    'इथे दाबा आणि लिहा: {}.',
  );
  static const pick = TourText(
    'Press here and choose from the list: {}.',
    'यहां दबाएं और सूची से चुनें: {}।',
    'इथे दाबा आणि यादीतून निवडा: {}.',
  );
  static const press = TourText(
    'Press here for: {}.',
    'इसके लिए यहां दबाएं: {}।',
    'यासाठी इथे दाबा: {}.',
  );
  static const chooseTitle = TourText('Choose One', 'एक चुनें', 'एक निवडा');
  static const choose = TourText(
    'Press the one you want: {}.',
    'जो चाहिए वह दबाएं: {}।',
    'जे हवे ते दाबा: {}.',
  );
  static const readTitle = TourText(
    'Only To Read',
    'सिर्फ पढ़ने के लिए',
    'फक्त वाचण्यासाठी',
  );
  static const read = TourText(
    'The app fills this in by itself. There is nothing to do here.',
    'इसे ऐप खुद भरता है। यहां कुछ करना नहीं है।',
    'हे ॲप स्वतः भरते. इथे काही करायचे नाही.',
  );
  static const submit = TourText(
    'Press this at the end. Only now is your work saved.',
    'आखिर में इसे दबाएं। तभी आपका काम सेव होता है।',
    'शेवटी हे दाबा. तेव्हाच तुमचे काम सेव्ह होते.',
  );
  static const number = TourText('Number', 'संख्या', 'आकडा');
  static const writeNumber = TourText(
    'Press here and write the number.',
    'यहां दबाएं और संख्या लिखें।',
    'इथे दाबा आणि आकडा लिहा.',
  );
  static const daysTitle = TourText('Numbers', 'अंक', 'आकडे');
  static const days = TourText(
    'Press the number you want, for example the day or the hour.',
    'जो अंक चाहिए उसे दबाएं, जैसे दिन या घंटा।',
    'हवा तो आकडा दाबा, उदा. दिवस किंवा तास.',
  );
  static const dateTitle = TourText('Date', 'तारीख', 'तारीख');
  static const date = TourText(
    'This date is used now. Press it to choose another one.',
    'अभी यह तारीख लगी है। दूसरी चुनने के लिए दबाएं।',
    'आत्ता ही तारीख लागू आहे. दुसरी निवडण्यासाठी दाबा.',
  );
  static const accountTitle = TourText('Account', 'खाता', 'खाते');
  static const account = TourText(
    'Everything about you and the app: shop, staff, language and logout.',
    'आप और ऐप की सभी बातें: दुकान, कर्मचारी, भाषा और लॉगआउट।',
    'तुमच्या आणि ॲपच्या सर्व गोष्टी: दुकान, कर्मचारी, भाषा आणि लॉगआउट.',
  );
  static const button = TourText('Button', 'बटन', 'बटण');
  static const window = TourText(
    'Let us look at everything here, one by one. Nothing is saved while you watch.',
    'आइए यहां सब कुछ एक-एक करके देखें। देखते समय कुछ सेव नहीं होता।',
    'चला इथे सर्व काही एकेक करून पाहू. पाहताना काही सेव्ह होत नाही.',
  );
  static const question = TourText(
    'The app asks before it goes on. Read the question, then press a button.',
    'आगे बढ़ने से पहले ऐप पूछता है। सवाल पढ़ें, फिर एक बटन दबाएं।',
    'पुढे जाण्यापूर्वी ॲप विचारते. प्रश्न वाचा, मग एक बटण दाबा.',
  );
  static const moreTitle = TourText(
    'Also On This Page',
    'इस पेज पर और भी',
    'या पेजवर आणखी',
  );
  static const more = TourText(
    'Now the smaller buttons and boxes that are left.',
    'अब बचे हुए छोटे बटन और खाने।',
    'आता उरलेली लहान बटणे आणि रकाने.',
  );
  static const offer = TourText('New Here?', 'यहां नए हैं?', 'इथे नवीन आहात?');
}
