/// Languages people can choose from, in alphabetical order.
///
/// There are about 7,000 living languages, so this holds the widely taught and
/// regional ones. People can also add a language that is not listed.
final List<String> worldLanguages = _names
    .split(RegExp(r'[,\n]'))
    .map((name) => name.trim())
    .where((name) => name.isNotEmpty)
    .toList()
  ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

const _names = '''
Abkhaz, Acehnese, Acholi, Adyghe, Afar, Afrikaans, Ainu, Akan, Albanian
Alsatian, American Sign Language, Amharic, Ancient Greek, Angika, Arabic
Aragonese, Aramaic, Armenian, Aromanian, Assamese, Assyrian Neo-Aramaic
Asturian, Auslan (Australian Sign Language), Avar, Awadhi, Aymara, Azerbaijani
Badaga, Bagheli, Bagri, Balinese, Balochi, Balti, Bambara, Banjar, Bashkir
Basque, Batak, Belarusian, Bemba, Bengali (Bangla), Berber (Tamazight), Betawi
Bhili, Bhojpuri, Bhutia (Sikkimese), Bikol, Bishnupriya Manipuri, Bislama, Bodo
Bosnian, Brahui, Braj Bhasha, Breton, British Sign Language, Buginese
Bulgarian, Bundeli, Burmese, Burushaski, Buryat
Cantonese, Cape Verdean Creole, Catalan, Cebuano, Chakma, Chamorro, Chechen
Cherokee, Chewa (Nyanja), Chhattisgarhi, Chittagonian, Choctaw, Chuukese
Chuvash, Cook Islands Maori, Coptic, Cornish, Corsican, Cree, Crimean Tatar
Croatian, Czech
Dagbani, Danish, Dargwa, Dari, Dhivehi (Maldivian), Dhundhari, Dinka, Dogri
Dutch, Dyula, Dzongkha
Edo, Efik, English, Erzya, Esperanto, Estonian, Ewe, Ewondo
Faroese, Fijian, Fiji Hindi, Filipino (Tagalog), Finnish, Flemish, Fon, French
French Sign Language, Frisian, Friulian, Fula, Fur
Ga, Gagauz, Galician, Garhwali, Garo, Georgian, German, German Sign Language
Gilbertese (Kiribati), Gondi, Greek, Greenlandic, Guarani, Gujarati, Gusii
Haitian Creole, Hakka Chinese, Halbi, Haryanvi, Hausa, Hawaiian, Hebrew, Herero
Hiligaynon, Hindi, Hindko, Hiri Motu, Hmong, Ho, Hokkien (Taiwanese), Hungarian
Iban, Ibibio, Icelandic, Ido, Igbo, Ilocano, Indian Sign Language, Indonesian
Ingush, Interlingua, Inuktitut, Irish, Italian
Jamaican Patois, Japanese, Japanese Sign Language, Javanese
Kabardian, Kabyle, Kachin (Jingpo), Kalmyk, Kamba, Kangri, Kannada, Kanuri
Karakalpak, Karbi, Karelian, Karen, Kashmiri, Kashubian, Kazakh, Khandeshi
Khasi, Khmer, Khorasani Turkic, Kikuyu, Kimbundu, Kinyarwanda, Kirundi, Kodava
Kokborok, Komi, Kongo, Konkani, Korean, Korku, Kosraean, Krio, Kuanyama, Kui
Kumaoni, Kumyk, Kurdish (Kurmanji), Kurdish (Sorani), Kurukh, Kutchi, Kyrgyz
Ladakhi, Ladino, Lahnda, Lakota, Lambadi (Banjara), Lao, Latin, Latvian, Laz
Lepcha, Lezgian, Limbu, Limburgish, Lingala, Lithuanian, Low German, Lozi
Luba-Kasai, Luganda, Luhya, Luo, Luxembourgish
Maasai, Macedonian, Madurese, Magahi, Maithili, Makassarese, Makhuwa, Malagasy
Malay, Malayalam, Maltese, Malvi, Mam, Manchu, Mandarin Chinese, Mandinka
Manipuri (Meitei), Manx, Maori, Mapudungun, Marathi, Mari, Marshallese, Marwari
Mauritian Creole, Mayan (Yucatec), Mazandarani, Mende, Meru, Mewari
Minangkabau, Mirandese, Mising, Mixtec, Mizo, Moksha, Mongolian, Montenegrin
Mossi (Moore), Mundari
Nagamese, Nahuatl, Nauruan, Navajo, Ndebele, Ndonga, Neapolitan, Nepali, Newari
Niuean, Nimadi, Norwegian, Nuer, Nyankole
Occitan, Odia (Oriya), Ojibwe, Old English, Oromo, Ossetian
Pahari, Palauan, Pali, Pangasinan, Papiamento, Pashto, Persian (Farsi)
Picard, Pohnpeian, Polish, Portuguese, Portuguese (Brazil), Punjabi
Quechua, Quiche
Rajasthani, Rajbanshi, Rapa Nui, Rohingya, Romanian, Romani, Romansh, Russian
Sadri (Nagpuri), Sami, Samoan, Sango, Sanskrit, Santali, Saraiki, Sardinian
Saurashtra, Scots, Scottish Gaelic, Serbian, Serer, Sesotho, Setswana
Seychellois Creole, Shan, Sherpa, Shina, Shona, Sicilian, Sidamo, Silesian
Sindhi, Sinhala, Slovak, Slovenian, Somali, Soninke, Sorbian, Spanish
Spanish Sign Language, Sranan Tongo, Sukuma, Sundanese, Surjapuri, Susu
Swahili, Swazi, Swedish, Swiss German, Sylheti, Syriac
Tahitian, Tajik, Talysh, Tamil, Tatar, Telugu, Temne, Teochew, Tetum, Thai
Tibetan, Tigre, Tigrinya, Tiv, Tok Pisin, Tokelauan, Tongan, Tsonga, Tulu
Tumbuka, Turkish, Turkmen, Tuvaluan, Tuvan, Twi
Udmurt, Ukrainian, Umbundu, Urdu, Uyghur, Uzbek
Varhadi, Venda, Venetian, Vietnamese, Volapuk
Walloon, Waray, Welsh, Wolaytta, Wolof, Wu Chinese (Shanghainese)
Xhosa
Yakut (Sakha), Yapese, Yiddish, Yoruba
Zapotec, Zarma, Zazaki, Zhuang, Zulu
''';
