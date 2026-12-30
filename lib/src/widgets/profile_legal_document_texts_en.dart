/// 《Meiqiu Pet用户协议》/《Meiqiu Pet隐私政策》**英文正文**：中文真源的**对照翻译**。
///
/// ## 口径
///
/// - 中文真源是 `widgets/profile_legal_document_widgets.dart` 里的 `_userAgreementSections` /
///   `_privacySections`，以及 `build()` 中的 `updateDate` / `lead` / `contact`；
///   本文件是**并列的第二份数据**，中文一个字符都没有改。
/// - **逐章节一一对应、不许合并、不许省略**：中文用户协议 18 章、隐私政策 18 章，
///   本文件同样 18 / 18，章节顺序与标题一一对应。法律英文必然比中文长，属正常数量级
///   差异（正文是长文滚动渲染，不受气泡类长度约束），**不得为了短而删条件、删免责、
///   删期限**。
/// - **表格标记**：正文里的表格由竖线分隔单元格、由换行分隔表头与数据行，
///   **表内不能出现空行**（空行会把一整个表拆成两个块），并且同一块内每行的单元格数
///   必须一致——否则 `_looksLikeTableBlock` 判定失败，表格会退化成一段普通正文
///   （见 `_parseTableRows`）。中文真源用全角竖线 `｜`（U+FF5C），本英文对照表用
///   **半角竖线 `|`**（英文正文里全角竖线是异体字符）；解析器两种都认，列数与中文表一致。
/// - 主体名称保留**中文法定名称并附英文**（法定主体名以中文登记名为准），
///   如 `南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.)`。
/// - 日期、期限、条款编号、邮箱里的**数字与中文版严格一致**。
///
/// ## 上线前必须经法务复核
///
/// 本文件是中文版的对照翻译（AI 辅助产出，**未经法务审阅**），属于长法律文本：
/// 提交审核 / 正式发布前必须由法务逐条复核英文措辞与法律效力，复核通过后才能随包发布。
/// 这是本仓库对长法律文本的登记要求（同款说明见 `profile/profile_messages.dart` 中
/// 《Meiqiu Pet会员协议》正文）。
library;

// ---------- build() 里的三段短文本（版本信息 / lead / contact） ----------

/// 用户协议 →「版本信息」段（对应中文：版本信息 / 发布日期 / 生效日期）。
const profileUserAgreementUpdateDateEn =
    'Version information\n'
    'Published: August 6, 2026\n'
    'Effective Date: August 6, 2026';

/// 隐私政策 →「发布/更新日期」段。
const profilePrivacyUpdateDateEn = 'Published / updated: August 5, 2026';

/// 用户协议 → 导语段（标题 + 主体 + 重要提示）。
const profileUserAgreementLeadEn =
    'Meiqiu Pet User Agreement\n'
    '南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.)\n\n'
    'Important notice\n'
    'Please read this agreement carefully before you register, sign in or use Meiqiu Pet and related services, and pay particular attention to the clauses on limitation of liability, payment rules, account handling, governing law and dispute resolution, which are highlighted in bold. By ticking the consent box, completing registration or actually using the service, you confirm that you have read this agreement and agree to it; if you do not agree, please stop registering or using the service. Where the law requires your separate consent for a matter, we will ask for it separately on the relevant page.\n\n'
    'This agreement does not exclude or limit the consumer rights you have under laws and regulations, and does not release us from the responsibilities we bear by law. Meiqiu Pet is not an emergency rescue, professional medical or personal/property safety service; please do not treat device alerts, AI results or pet health analysis as the only basis for your decisions.';

/// 隐私政策 → 导语段（标题 + 主体 + 生效日期 + 邮箱 + 提示）。
const profilePrivacyLeadEn =
    'Meiqiu Pet Privacy Policy\n'
    '南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.)\n'
    'Effective Date: August 5, 2026\n'
    'Privacy contact: Me → Help & feedback in the app\n\n'
    'Note: this policy applies to the "Meiqiu Pet" app and the related services operated by 南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.). Please read it carefully before use, and pay particular attention to the clauses on sensitive personal information, system permissions, third-party sharing and your rights, which are highlighted in bold.';

/// 用户协议 → 末尾「联系我们」段。
const profileUserAgreementContactEn =
    'Contact us\n\n'
    'If you have questions, complaints or suggestions about this agreement, your account, orders, devices, membership, "Furballs" or other services, you can contact us in the following ways:\n\n'
    'Operating entity: 南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.)\n'
    'Contact: Me → Help & feedback in the app\n\n'
    'We will deal with it as soon as possible after verifying the necessary information. The handling period for requests concerning personal information rights is governed by the Meiqiu Pet Privacy Policy and applicable law.';

/// 隐私政策 → 末尾「联系我们」段。
const profilePrivacyContactEn =
    'If you have questions, comments or complaints about this policy, our handling of personal information or the protection of minors, or if you wish to exercise your rights, please contact us through "Me" → "Help & feedback" in the app. We will handle your request and reply in accordance with the law after verifying your identity.';

// ---------- 《Meiqiu Pet用户协议》正文（18 章，与 _userAgreementSections 一一对应） ----------

/// 用户协议正文：章节标题 + 正文，顺序与中文表完全一致。
const profileUserAgreementSectionsEn = <(String, String)>[
  (
    'Parties and scope',
    'This agreement is made between you and 南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.) (referred to below as "we", "us" or "our"), and applies to the "Meiqiu Pet" application, website, smart device connection features and the related services we provide. Different devices, membership plans, shop products or third-party services may be subject to specific rules shown on the relevant page; where those specific rules are inconsistent with this agreement, the specific rules prevail for that particular service, but they may not reduce the rights you enjoy under the law.\n\n'
        'We may release or adjust features step by step according to how the product is operated. The features actually available, the supported devices, the prices, the scope of benefits and the technical conditions are those shown on the page and actually provided when you use the service.',
  ),
  (
    'Account registration, sign-in and security',
    'You may register or sign in with your mobile number, SMS verification code and password as prompted on the page, or, where available, through third-party accounts such as WeChat or Apple. You should provide true, accurate, complete and lawful information and update it promptly. When you use a third-party sign-in, the third-party account service is provided by the relevant provider, and its rules also apply.\n\n'
        'You should keep your account, password and verification codes safe, and must not rent, lend, transfer or sell your account. Risks caused by your own disclosure or handing over of account credentials, or by your failure to keep them safe, are borne by you in accordance with the law, except where they are caused by us. If you find that your account has been used by someone else, that a device has been bound abnormally or that there are other security risks, please change your credentials immediately and contact us. We will help verify and handle the matter within a reasonable scope.\n\n'
        'In principle an account may only be used by the person who registered it. When you invite other members through family sharing, you should confirm their identity and set permissions reasonably; the family administrator and each member are separately responsible for their own actions within the scope they are authorised for. Before you remove a member, leave a family or transfer a device, you should check the device, the pet profiles, the shared content and the permission status.',
  ),
  (
    'Pet profiles and family sharing',
    'You can create and edit pet profiles recording your pet\'s name, breed, age, weight, health and care information, and share them with family members by invitation, QR code or other means. You should make sure that the information you upload or fill in is lawful and accurate, and that you have obtained the necessary authorisation from the people concerned.\n\n'
        'Family sharing may let members view or operate pet profiles, device status, care records, location trails, videos or other family content. The system provides permission management as shown on the page, but all members should still handle family privacy with care. Losses caused by a member going beyond the authorisation actually given, forwarding content without permission or offline disputes are borne by the responsible party in accordance with the law; if you notice anything unusual, revoke the permission promptly and contact us.',
  ),
  (
    'Smart devices and connected services',
    'Meiqiu Pet can connect to cameras, feeders, water fountains, litter boxes, GPS collars and other compatible devices. Device capabilities are affected by factors such as the model, firmware, network, power supply, installation environment, pet behaviour and third-party underlying services. Please install, maintain and safety-check devices according to the manual, and make sure the environment meets the device requirements.\n\n'
        'Remote control, automatic feeding, drinking monitoring, litter records, location, trails and geofencing are assistive care features and may be delayed, inaccurate, may miss events, disconnect or fail to run. You should check them against the actual situation on site, and should not use them in place of in-person supervision, professional diagnosis or emergency measures. If your pet may be lost, shows abnormal health signs, or a device overheats, jams or leaks, please deal with it in person first and contact the relevant professional service.\n\n'
        'Device warranty, returns and exchanges, repairs and after-sales service are governed by the product page, the order information, the documentation supplied with the device and the law. If a device is provided by a third party, that third party may bear the corresponding responsibility for hardware quality and after-sales service, and we will provide the necessary assistance in accordance with the law.',
  ),
  (
    'Camera, audio, cloud playback and location features',
    'Before you turn on live view, recording, snapshots, two-way audio, cloud playback, sound capture, location or trail features, you should make sure that the device is installed and used lawfully, and that you have given adequate notice to, and obtained the necessary authorisation from, family members, visitors, employees or other people who may enter the capture area. Do not install devices in bathrooms, changing areas, other people\'s homes or any other place where there is a high expectation of privacy or where you have no right to capture.\n\n'
        'You must not use these features to peep at, eavesdrop on, track or harass others, or to unlawfully make or spread content that contains personal privacy, trade secrets or other protected information. If your installation, sharing, downloading, distribution or other use infringes a third party\'s rights, you bear the corresponding responsibility in accordance with the law; if we receive a valid complaint or a regulatory request, we may lawfully restrict access, retain necessary records or cooperate with an investigation.\n\n'
        'The cloud storage period, video resolution, download permissions and supported devices are governed by the relevant plan or the page description. When the storage period ends, or after you delete content, delete your account or the service ends, the relevant content is handled according to the applicable rules and the Meiqiu Pet Privacy Policy. Please back up in time any content that matters to you and that you are allowed to keep.',
  ),
  (
    'Health care, AI and generated content',
    'Health trends, feeding suggestions, sound translation, behaviour analysis and other AI features may be generated from the information you submit, device data or the material you select. Such results are limited by data quality and algorithm capability, may be inaccurate, incomplete or unsuitable for a particular pet, are for everyday care reference only, and do not constitute a veterinary diagnosis, a treatment plan or professional advice.\n\n'
        'For AI services that consume membership benefits or "Furballs", we will show the estimated cost and your available benefits before you confirm generation. Browsing candidate material, previewing or filtering alone should not deduct the "Furballs" used to generate a finished item; if generation ultimately fails for system reasons and no result is delivered, we will return the benefits or "Furballs" already deducted in accordance with the page rules, unless the law provides otherwise.\n\n'
        'You should make sure that the images, audio, video, text and other material you upload is lawfully held by you or that you are authorised to use it. AI output may resemble other people\'s content and may contain bias. Before you publish it, use it commercially or make important decisions based on it, you should review its lawfulness, accuracy and suitability yourself.',
  ),
  (
    'User content and code of conduct',
    'You keep your rights in user content that you lawfully hold rights to. To provide you with storage, display, processing, sharing and generation features, you grant us a non-exclusive, revocable (without affecting lawful processing before revocation) and royalty-free licence to use it to the extent necessary for the service. Without your separate consent, we will not use your non-public user content for public promotion unrelated to providing this service.\n\n'
        'You must not use Meiqiu Pet for unlawful activities or activities that infringe other people\'s rights, including but not limited to:\n'
        '• Posting or spreading content that is unlawful, harmful, fraudulent, obscene or violent, that insults or defames others, or that infringes other people\'s privacy, intellectual property or other lawful rights;\n'
        '• Cracking, disrupting or attacking the service or devices, bypassing technical restrictions, bulk-registering accounts, farming rewards, cheating or carrying out abnormal transactions;\n'
        '• Scraping, copying or selling service data without permission, or using the service to develop a product that materially substitutes for ours;\n'
        '• Impersonating others, faking identity, or using family sharing, camera, location or two-way audio features to monitor, harass or otherwise act improperly;\n'
        '• Any other act prohibited by laws and regulations.\n\n'
        'We may, on the basis of laws and regulations, this agreement and reasonable evidence, take necessary measures against offending content or accounts, such as asking you to make corrections, limiting features, suspending the service, deleting unlawful content or terminating the service. Before or after taking such measures, we will explain the reason to you and provide a channel for appeal, to the extent the law allows and the handling of the risk is not affected.',
  ),
  (
    'Membership',
    'Membership names, prices, validity periods, cloud playback days, AI benefits, shop discounts and other benefits are those shown on the purchase page. You should check the plan, the term, the effective time and the scheduling rules before paying. After a successful purchase, the membership may take effect immediately or be scheduled in the order shown on the page. Benefits may be limited by device, number of uses, region or app version.\n\n'
        'If auto-renewal is offered in the future, we will clearly explain the billing cycle, the amount and how to cancel before you enable it, and will obtain your separate consent; we will not enable it without valid authorisation. Membership refunds, cancellation and expiry are handled according to the purchase page, the applicable platform rules and the law. If paid core benefits cannot be used for reasons attributable to us, we will provide a remedy, an extension, a refund or another reasonable solution in accordance with the law.',
  ),
  (
    'The "Furballs" virtual asset',
    '"Furballs" are a virtual asset used inside Meiqiu Pet to redeem designated digital services or benefits. They are not legal tender, deposits, securities or a general payment instrument, they earn no interest, and unless the law or the page rules expressly allow it, they may not be cashed out, transferred or traded outside the platform. Records of what you earn and spend are based on our system records and the page display.\n\n'
        '"Furballs" given as task rewards, sign-up gifts or campaign gifts may be subject to claim conditions, scope of use or validity periods; "Furballs" you buy with money are handled according to the purchase page and the law. We will not, by changing the rules, reduce without good reason the paid benefits you have lawfully obtained. If you are charged in error or twice, or a system fault occurs, you can contact us to have it checked and corrected.',
  ),
  (
    'Shop, orders, payment and after-sales',
    'Shop product names, specifications, prices, stock, discounts, shipping fees, dispatch times and after-sales conditions are those shown on the page when you submit your order. After submitting an order, you should check the delivery information and the product information. Extra costs caused by information you filled in incorrectly are borne by the responsible party in accordance with the law.\n\n'
        'Payment services may be provided by banks, payment institutions or app stores. The payment result is based on the order status and the payment institution\'s records; if you are charged twice, the result is unknown or a refund goes wrong, please keep the evidence and contact us. Delivery is provided by the relevant carrier, and delivery times may be affected by region, weather, traffic and public holidays.\n\n'
        'The scope of and exceptions to returns and exchanges, quality guarantees, repairs and the seven-day no-reason return are governed by the nature of the product, the page description and the laws on the protection of consumer rights. Whether no-reason returns apply to custom-made products, or to pet supplies that affect safety or hygiene once unsealed, depends on the law and the prominent notice on the purchase page.',
  ),
  (
    'Intellectual property',
    'The intellectual property in the Meiqiu Pet software, interface design, trademarks, text, graphics, audio and video, algorithms, databases and related technology belongs to us or to the relevant rights holders. Without permission, you must not copy, modify, reverse engineer, rent, sell, distribute or otherwise use them beyond what this agreement allows, except as permitted by law.\n\n'
        'This agreement does not transfer any intellectual property. You may use the content we deliver to you for personal, non-commercial purposes within the features and rules of the service; where particular products, templates, music or third-party material carry their own licence conditions, those conditions apply.',
  ),
  (
    'Third-party services',
    'Meiqiu Pet may include third-party services such as account sign-in, payment, maps, delivery, push notifications or device manufacturers. When you tap or use a third-party service, the third party may provide it to you under its own agreement and privacy rules. We select partners and take the necessary management measures in accordance with the law, but we cannot control services that third parties operate independently. Problems caused by a third party itself are borne by the responsible party in accordance with the law; we will help you deal with them in line with the law and the scope of our cooperation.',
  ),
  (
    'Personal information and privacy',
    'We take the protection of personal information and privacy seriously. To learn how we collect, use, store, share and protect your personal information, and how you can exercise your rights to access, correct, delete, withdraw consent and delete your account, please read the Meiqiu Pet Privacy Policy. This agreement and the Privacy Policy together form the important rules for your use of the service; for matters involving the handling of personal information, the Privacy Policy and the relevant consent pages prevail.',
  ),
  (
    'Service changes, interruptions and force majeure',
    'We may adjust parts of the service because of maintenance and upgrades, security risks, operational adjustments, changes in laws or policies, or changes of partners. For changes that may significantly affect your rights, we will notify you within a reasonable period through in-app prompts, announcements, messages or other appropriate means, and will provide options or remedies in accordance with the law.\n\n'
        'If the service is interrupted by unforeseeable, unavoidable and insurmountable events such as natural disasters, public health emergencies, government action, failures of network infrastructure or telecom carriers, or hacker attacks, each party bears responsibility as provided by law. We will take reasonable measures to reduce the impact and restore the service as soon as possible. This agreement does not exclude or limit our liability for our intentional acts or gross negligence, for breach of our statutory duties, or in any case where liability may not be excluded or limited by law.',
  ),
  (
    'Account deletion and termination',
    'You can apply to delete your account through the deletion entry provided in the app, or contact us using the contact details set out in this agreement. Before deleting your account, please deal with unfinished orders, after-sales requests, membership, paid "Furballs", device unbinding and family sharing, and back up important content. We will carry out the necessary verification based on account security, performance of transactions and legal requirements, and will process the deletion once the conditions are met.\n\n'
        'After your account is deleted or this agreement ends, we will stop providing the corresponding services and will handle personal information in accordance with the Meiqiu Pet Privacy Policy and the law. Transaction, log and other information that must be kept by law will be kept in a restricted way within the statutory period. Clauses on orders, after-sales service, fee settlement, intellectual property, liability and dispute resolution that have lawfully arisen do not automatically lapse because the agreement ends.',
  ),
  (
    'Use by minors',
    'If you are a minor under 18, you should use the service under the guidance and supervision of your guardian, after your guardian has read and agreed to this agreement. Decisions involving paid purchases, device installation, camera and audio capture, location sharing or publicly posted content should be made by your guardian. We handle minors\' personal information in accordance with the law and the Meiqiu Pet Privacy Policy.',
  ),
  (
    'Updates to this agreement',
    'We may update this agreement because of laws and regulations, regulatory requirements or changes to the service. For updates that significantly affect your rights and obligations, we will notify you by pop-up, in-app message, announcement or other prominent means, and will obtain your consent again where the law requires it. The updated content takes effect on the date stated in the notice; if you do not agree, you may stop using the relevant services and apply to delete your account. Transactions and benefits that arose before the update are in principle handled under the rules in force at the time, unless the law provides otherwise.',
  ),
  (
    'Governing law and dispute resolution',
    'The formation, effectiveness, performance and interpretation of this agreement, and the resolution of disputes under it, are governed by the laws of the mainland region of the People\'s Republic of China. If a dispute arises out of this agreement or the service, both parties should first try to resolve it amicably; if that fails, you may complain to the relevant administrative department or a consumers association, apply for mediation, or bring a lawsuit before a competent people\'s court in accordance with the law. This clause does not limit a consumer\'s right to choose the place of jurisdiction for dispute resolution under the law.',
  ),
];

// ---------- 《Meiqiu Pet隐私政策》正文（18 章，与 _privacySections 一一对应） ----------

/// 隐私政策正文：章节标题 + 正文，顺序与中文表完全一致。
///
/// 第 3 / 4 / 5 / 7 / 9 章的表格列数与中文版一致，单元格用**半角竖线 `|`**
/// 分隔（中文真源用全角 `｜`，解析器两种都认），
/// 表内不出现空行（否则 `_looksLikeTableBlock` 判定失败会退化成正文）。
const profilePrivacySectionsEn = <(String, String)>[
  (
    '1. Scope and operator',
    '"Meiqiu Pet" is operated by 南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.) (referred to below as "we", "us" or "our"). This policy explains how we handle personal information when you use features such as your account, pet profiles, smart devices, health care, family sharing, content, membership and the shop.\n\n'
        'This policy does not apply to products or services provided independently by third parties. Where a third party handles personal information on its own, please also read its privacy policy or the description on its page.',
  ),
  (
    '2. Basic principles we follow when handling personal information',
    '• Clear purpose and data minimisation: we handle only the information necessary to provide a specific feature, and we will not stop providing other features because you refuse information that is not necessary.\n'
        '• Openness and transparency: we explain the purpose, methods and scope of handling through this policy, the feature pages and the system permission pop-ups.\n'
        '• User control: you can manage permissions, sharing relationships, device binding and content, and exercise your rights to access, correct, copy, delete, withdraw consent and delete your account in accordance with the law.\n'
        '• Security safeguards: we use measures such as access control, transmission protection, permission isolation, security audits and emergency response.',
  ),
  (
    '3. How we collect and use personal information',
    'Different versions and device models may support different features. We handle the information below only when you use the relevant feature.\n\n'
        'Scenario|Information handled|Purpose of handling|How it is handled\n'
        'Account registration and sign-in|Mobile number, encrypted verification data for SMS codes and passwords, sign-in time and account status|Create the account, verify identity, sign you in and keep the account secure|Provided by you / generated by the system\n'
        'Third-party sign-in|Public information of the third-party account, user identifier and authorisation credentials|Sign in with the third-party account you choose|Obtained from the third party with your authorisation\n'
        'Pet profiles|Pet photos, name, type, age, breed and the details you actively fill in|Create, display and manage pet profiles|Provided by you\n'
        'Family sharing|Share QR code, account identifiers of the shared members, join time, authorised scope and operation records|Invite family members to view or manage pets and devices together|Provided by you / generated by the system\n'
        'Smart devices|Device type, serial number, binding relationship, online status, firmware version, operating data and fault logs|Discover, bind, control and maintain feeders, water fountains, litter boxes, cameras, collars and similar devices|Uploaded by the device / collected automatically\n'
        'Health and care|Drinking, eating, activity, exercise, toileting, weight, timing and manual records|Show your pet\'s daily records, trends and reminders|Uploaded by the device / provided by you\n'
        'Location and geofencing|Collar location, trails, positioning time and fence settings|Provide location viewing, activity trails and safety reminders|Obtained from the device or system with your authorisation\n'
        'Camera and cloud playback|Live view, event clips, snapshots, recordings, playback and deletion records|Live monitoring, keeping event clips, cloud playback, download and sharing|Uploaded by the device / triggered by you\n'
        'Sound and two-way audio|Microphone audio, talk instructions, sound events and analysis results|Two-way audio, sound capture, event recognition and translation|Triggered by you / uploaded by the device\n'
        'Happy Time and private memories|The images, videos, captions, occurrence times and source devices you actively save|Save and manage private memories in Happy Time|Provided by you / uploaded by the device\n'
        'Membership and Furballs|Membership tier, validity period, Furball balance and earning and spending details|Provide membership benefits, settle virtual benefits and let you check records|Generated by the system\n'
        'Shop, orders and after-sales|Recipient, mobile number, address, products, order amount, payment status, delivery and after-sales records|Place orders, confirm payment, deliver, refund and provide after-sales service|Provided by you / returned by third parties\n'
        'Customer support and feedback|Your feedback, contact details, and any images or logs you actively submit|Handle enquiries, complaints, faults and improvement suggestions|Provided by you\n'
        'Security and operational reliability|Device model, operating system, app version, network type, IP address, sign-in and operation logs, crash information|Keep accounts, devices and the system secure, locate faults and improve stability|Collected automatically',
  ),
  (
    '3.1 Sensitive personal information',
    'When you use the relevant features, precise location, camera images and sound inside the home, transaction and delivery information, and account information that may identify you may constitute sensitive personal information. We handle it only where necessary to provide a specific feature, and we obtain your authorisation through permission pop-ups, feature descriptions or separate consent as appropriate. Refusing does not affect other features that do not rely on that information.\n\n'
        'Cameras, sound devices and family sharing may involve information about other family members and visitors. Please make sure you have lawful authority before starting recording, two-way audio, sharing or uploading, and inform the people concerned where necessary.',
  ),
  (
    '3.2 AI features',
    'When you actively use features such as pet recognition, clip generation, titles and copy, or sound analysis, we handle the content you choose to submit and the necessary pet, device and task information. We will not make automated decisions that significantly affect your rights based only on the analysis results. You can choose not to use the feature and can delete the input or the results; where we use external providers, we will disclose them in the third-party list or on the feature page before release.',
  ),
  (
    '4. System permissions',
    'System permissions are controlled by you by default. If a permission is denied, only the corresponding feature may be unavailable; you can turn it off at any time in your device settings.\n\n'
        'Permission|Purpose of use|When it is requested\n'
        'Camera|Take pet photos, scan devices or share QR codes|When you take a photo, scan a code or bind a device\n'
        'Photos / gallery|Choose a pet avatar or material, save QR codes, snapshots and generated videos|When you select, save or upload content\n'
        'Microphone|Two-way audio on cameras, sound device capture or testing|When you turn on two-way audio or a sound feature\n'
        'Bluetooth|Discover, provision and bind nearby smart devices|When you add or connect a Bluetooth device\n'
        'Location|Collar location, activity trails and geofencing; some systems may also link Bluetooth scanning with location permission|When you use location, geofencing or device discovery\n'
        'Local network / Wi-Fi|Discover devices on the local network and complete device provisioning|When you add or connect a smart device\n'
        'Notifications|Receive device alarms, geofence reminders and service and order status messages|After you allow notifications\n\n'
        'We do not require access to your contacts, text message content, call records or list of installed apps as a precondition for the basic features of Meiqiu Pet. We will also not read clipboard content unless a clear feature need genuinely arises in the future and we explain it separately.',
  ),
  (
    '5. Push services and third-party SDKs',
    'To send device alarms, geofence reminders and service notifications to phones of different brands, the Android version may integrate the push SDK of the manufacturer matching your phone brand; iOS sends notifications through the Apple Push Notification service (APNs). Manufacturer services may handle the necessary information when the app starts, when push registration happens, when a message is delivered or when you tap a notification.\n\n'
        'Service|Provider|Information that may be handled|Purpose|Privacy rules\n'
        'Huawei Push|华为终端有限公司 (Huawei Device Co., Ltd.)|AAID, app token, app and device information, network information, push records|Device alarms and service notifications|Privacy policy (https://consumer.huawei.com/cn/privacy/privacy-policy/)\n'
        'Xiaomi Push MiPush|小米移动软件有限公司 (Xiaomi Mobile Software Co., Ltd.)|Device identifiers (such as OAID and Android ID, depending on the system and SDK version), device model, app and network information, push logs|Device alarms and service notifications|Privacy policy (https://dev.mi.com/console/doc/detail?pId=1822)\n'
        'vivo Push|广东天宸网络科技有限公司 (Guangdong Tianchen Network Technology Co., Ltd.)|Device identifiers, device and app information, network information, push and fault logs|Device alarms and service notifications|Privacy policy (https://www.vivo.com.cn/about-vivo/privacy-policy)\n'
        'OPPO Push OPush|广东欢太科技有限公司 (Guangdong Huantai Technology Co., Ltd.)|Device identifiers, device and app information, network information, notification status and message delivery results|Device alarms and service notifications|Privacy policy (https://open.oppomobile.com/wiki/doc#id=10288)\n'
        'Apple APNs (system service)|Apple Inc.|Device push token, app information, notification content and the network information needed for delivery|Device alarms and service notifications on iOS|Privacy policy (https://www.apple.com/legal/privacy/)\n\n'
        'A single device usually uses only the push channel matching its system or brand. The exact SDK versions, the actual fields and the privacy rules are those of the official release and the provider\'s latest documentation. If we add SDKs other than push SDKs in the future, we will update this list before integrating them and fulfil our duties of notice and consent in accordance with the law.',
  ),
  ('6. How we entrust, share, transfer and publicly disclose information', ''),
  (
    '6.1 Entrusted processing',
    'To provide cloud computing, object storage, SMS, content processing, customer support or security services, we may entrust professional service providers with the necessary information. We set the purpose, period, methods, types of information, protection measures and the responsibilities of both parties by contract, and we supervise how the entrusted party handles the information. Once the specific providers are confirmed, we will disclose them in the in-app third-party list or on the relevant feature page.',
  ),
  (
    '6.2 Sharing',
    'We do not sell your personal information. We share it only in the following necessary cases:\n'
        '• Push services: we provide the information needed to send notifications to the phone manufacturer matching your device or to Apple.\n'
        '• Payment services: after you actively choose a payment method, we provide the payment institution with the order number, the amount and the information necessary to complete the payment; bank card details, payment passwords and similar information are usually handled directly by the payment institution.\n'
        '• Delivery and after-sales: to ship products or handle after-sales requests, we provide the merchant, warehouse, carrier or after-sales provider with delivery and order information.\n'
        '• Family sharing: following your own action, we show the invited member the pets, devices, health records or content within the scope you authorise.\n'
        '• Legal requirements: we provide information as required by laws and regulations, for the resolution of litigation or disputes, or at the lawful request of administrative or judicial authorities.\n\n'
        'If a sharing activity requires separate consent, we will obtain your consent separately beforehand. Where a third party uses the information for its own independent purposes, it should explain this to you directly and bear the corresponding responsibility.',
  ),
  (
    '6.3 Transfer and public disclosure',
    'In principle we do not transfer or publicly disclose your personal information. If a transfer is genuinely necessary because of a merger, split, restructuring or asset transfer, we will inform the recipient and require it to remain bound by this policy; if the purpose or method of handling changes, the recipient must obtain your consent again. Public disclosure takes place only with your separate consent or as otherwise provided by law.',
  ),
  (
    '7. Storage periods and location',
    'In principle, we store within the territory of the People\'s Republic of China the information collected during operations in that territory. If cross-border provision is genuinely needed in the future, we will complete the applicable procedures such as notice, separate consent, security assessment or standard contracts in accordance with the law.\n\n'
        'Type of information|Retention period\n'
        'Account and pet profiles|While the account exists; deleted or anonymised within a reasonable period after account deletion or content deletion, unless the law provides otherwise\n'
        'Candidate event clips|Kept for 72 hours by default; where the feature page gives a different specific notice, that notice prevails\n'
        'Manually recorded clips|Kept for 7 days by default; where cloud services you actively save, generate or buy have their own period, the notice on the page prevails\n'
        'Generated or saved content|Kept until you actively delete it, the service expires or the account is deleted; we remind you according to the page rules before expiry\n'
        'Location, device and health records|Kept for the shortest period necessary to provide device, trail and care services; the specific period is explained on the relevant page\n'
        'Order, payment and after-sales records|Kept for the periods required by the applicable laws on e-commerce, tax, accounting and dispute resolution\n'
        'Network and security logs|Kept as required by applicable law; no less than six months where the law requires it\n\n'
        'After the retention period ends, we delete or anonymise the relevant information. If backup mechanisms prevent immediate deletion, we isolate it and restrict further handling until the backup is updated or cleared.',
  ),
  (
    '8. How we protect information security',
    '• We use measures such as transmission encryption, access control, permission tiers, log audits, data backups and security monitoring.\n'
        '• We limit access to personal information by employees and partners, and reduce risk through confidentiality obligations, training and audits.\n'
        '• If a leak, tampering or loss occurs or may occur, we take remedial measures immediately and, in accordance with the law, report to the relevant authorities and notify the affected users.\n\n'
        'The internet environment is not absolutely secure. Please keep your account, verification codes and device share QR codes safe and do not give them to unrelated people; contact us promptly if you notice anything unusual.',
  ),
  (
    '9. How you manage your personal information',
    'You can manage your information through the "Me", "Settings", "Pet management", "Device management", "Family sharing" and "Orders" pages in the app, or contact us through the "Me" → "Help & feedback" entry in the app. We will handle your request in accordance with the law after verifying your identity.\n\n'
        'Right|How to exercise it\n'
        'Access and copy|View account, pet, device, health, order, membership and content information; you can contact us to request a copy\n'
        'Correct and complete|Edit your details on the relevant page, or contact us about information you cannot change yourself\n'
        'Delete|Delete pet profiles, manual records, videos or sharing relationships; if you cannot delete something yourself, you can submit a request\n'
        'Withdraw consent|Turn off system permissions, leave a sharing relationship, unbind devices or stop using the relevant features; withdrawal does not affect the lawfulness of earlier handling\n'
        'Account deletion|Submit through "Me — Settings — Account and security — Delete account"; before deletion you need to deal with unfinished orders, after-sales matters, device binding or other necessary items\n'
        'Complaints and explanations|Submit via "Me" → "Help & feedback" in the app\n\n'
        'To keep things secure, we may ask you to verify your account identity. In principle we will reply within fifteen working days; if the case is complex or the law provides otherwise, we will explain the progress. For requests that are unreasonably repetitive, beyond a reasonable scope, likely to harm other people\'s lawful rights, or that the law allows us to refuse, we may decline in accordance with the law and explain why.',
  ),
  (
    '10. Handling after account deletion',
    'After your account is deleted you will no longer be able to sign in, and the related pet profiles, device management relationships, membership and Furball benefits may not be recoverable. After identity verification, settlement of outstanding matters and the necessary waiting process, we will delete or anonymise the related personal information, except for orders, transactions, security logs and dispute materials that laws and regulations require us to keep; while we keep them, we use them only for statutory obligations or for handling disputes.',
  ),
  (
    '11. Protection of minors',
    'Meiqiu Pet is mainly intended for adults. Users under 18 should use it under the guidance of a guardian; for children under 14, a guardian should read and agree to the relevant rules on the protection of children\'s personal information before use. If we find that we have handled a child\'s personal information without the guardian\'s consent, we will verify this in accordance with the law and delete it or take other necessary measures as soon as possible. Guardians can contact us through "Me" → "Help & feedback" in the app.',
  ),
  (
    '12. Policy updates',
    'We may update this policy as features, service providers or legal requirements change. If there are significant changes to the purpose or methods of handling, the types of information, the parties we share with or your rights, we will tell you through an in-app pop-up, an in-app notification or other prominent means; where the law requires consent again, we will obtain your consent again. The updated policy will show its date on the page.',
  ),
  (
    '13. Contact us',
    'Operator: 南京煤球科技有限公司 (Nanjing Meiqiu Technology Co., Ltd.)\n'
        'Privacy contact: Me → Help & feedback in the app',
  ),
];
