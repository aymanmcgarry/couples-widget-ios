#!/usr/bin/env python3
"""Breaks one line of a screen at a time and runs the test that should notice. For a Mac; Core/ has break_lines.py.

    python3 scripts/break_screens.py PHONE [PART/OF or NUMBERS]     PHONE is a simulator's id

Every line of the five main screen files is here once, except what a simulator can't show: the real camera, its flash and
its other side, the pages that open in other apps, and whether Photos got the large copy. Run the tests on the unbroken code first.
"""
import subprocess, sys, time

COMPOSE, PLUS, ALBUM, MAIN, SETTINGS, STORE = ("App/%s.swift" % name for name in ("ComposeView", "PlusView", "AlbumViews", "MainView", "SettingsView", "PlusStore"))
D, W, S = "SillUITests/DetailTests/test", "SillUITests/WalkthroughTests/test", "SillUITests/StoreTests/test"

BREAKS = [
    # ComposeView: a photo, words, a name
    (COMPOSE, "stage == .ended }", "stage == .together }", D + "TheCameraWithoutPlus"),
    (COMPOSE, "{ model.store.deleteDraft(); dismiss() }", "{ dismiss() }", D + "AnUnfinishedPhotoComesBackWhole"),
    (COMPOSE, "{ model.store.deleteDraft(); dismiss() }", "{ model.store.deleteDraft() }", D + "TheCameraWithoutPlus"),
    (COMPOSE, "                strokes = []\n", "", D + "AnotherPhotoStartsClean"),
    (COMPOSE, "                frame = \"\"\n", "", D + "AnotherPhotoStartsClean"),
    (COMPOSE, "                data = small\n", "                data = data ?? small\n", D + "AnotherPhotoStartsClean"),
    (COMPOSE, "                picture = image\n                strokes", "                picture = picture ?? UIImage()\n                strokes", D + "ADrawingIsSent"),
    (COMPOSE, "model.store.saveDraft(small, words: words)", "_ = 0", D + "APhotoWithoutWordsIsKept"),
    (COMPOSE, ".onAppear(perform: resume)", "", D + "AnUnfinishedPhotoComesBackWhole"),
    (COMPOSE, "model.store.saveDraft(data, words: new)", "_ = data", W + "ClosingTheAppKeepsAnUnfinishedPhoto"),
    (COMPOSE, "if name.isEmpty { name = model.state.myName }", "name = \"\"", D + "TheFirstPhotoAndTheName"),
    (COMPOSE, "{ isDrawing = false; step = .camera }", "{ dismiss() }", D + "AnotherPhotoStartsClean"),
    (COMPOSE, "Text(isDrawing ? \"Draw on it\" : \"A few words?\")", "Text(\"A few words?\")", W + "DrawOnAPhoto"),
    (COMPOSE, "if isFirst { Button(action: next)", "if !isFirst { Button(action: next)", D + "TheFirstPhotoAndTheName"),
    (COMPOSE, "Image(uiImage: picture).resizable().scaledToFill()", "Image(uiImage: picture).resizable().scaledToFit()", W + "SendAnother"),
    (COMPOSE, "color: ink, isDrawing: isDrawing", "color: .white, isDrawing: isDrawing", W + "DrawOnAPhoto"),
    (COMPOSE, "PhotoWords(words: words, detail", "PhotoWords(words: \"\", detail", W + "SendAnother"),
    (COMPOSE, ".clock(in: TimeZone.current.identifier), size", ".clock(in: \"Europe/Madrid\"), size", W + "SendAnother"),
    (COMPOSE, "min(21, photo.size.width * 0.11)", "44", W + "SendAnother"),
    (COMPOSE, "photo.size.width * 0.11), frame: frame)", "photo.size.width * 0.11))", W + "FramesAndIdeas"),
    (COMPOSE, ".overlay { FrameView(frame).padding(5) }", "", W + "FramesAndIdeas"),
    (COMPOSE, "FrameView(frame).padding(5)", "FrameView(frame)", W + "FramesAndIdeas"),
    (COMPOSE, ".clipShape(PhotoShape())", "", W + "SendAnother"),
    (COMPOSE, ".overlay { PhotoShape().strokeBorder(.white, lineWidth: 6) }", "", W + "SendAnother"),
    (COMPOSE, ".aspectRatio(0.83, contentMode: .fit)", ".aspectRatio(1.3, contentMode: .fit)", W + "SendAnother"),
    (COMPOSE, "if !isDrawing {\n", "if isDrawing {\n", W + "DrawOnAPhoto"),
    (COMPOSE, "if !isFirst { frameMenu }", "frameMenu", W + "StartAndInvite"),
    (COMPOSE, "changed: keepDrawing) { isDrawing = false }", "changed: keepDrawing) {}", D + "ADrawingIsSent"),
    (COMPOSE, "strokes: $strokes, changed: keepDrawing)", "strokes: .constant(strokes), changed: keepDrawing)", W + "DrawOnAPhoto"),
    (COMPOSE, "text: $words, limit: Limits.words", "text: $words, limit: Limits.words + 1", D + "WordsStopAtThirtyLetters"),
    (COMPOSE, "Button(\"Send to \\(model.state.partnerInline)\", action: next)", "Button(\"Send to \\(model.state.partnerInline)\") {}", W + "SendAnother"),
    (COMPOSE, "LinearGradient.day; LinearGradient.night }.ignores", "LinearGradient.night; LinearGradient.day }.ignores", W + "SendAnother"),
    (COMPOSE, "PlusView(isAboutFrames: true)", "PlusView()", W + "FramesAndIdeas"),
    (COMPOSE, "Button(\"No frame\") { frame = \"\" }", "Button(\"No frame\") {}", D + "AFrameIsSent"),
    (COMPOSE, "if model.hasPlus { frame = set.frame } else { seePlus() }", "frame = set.frame", W + "FramesAndIdeas"),
    (COMPOSE, "if model.hasPlus { frame = set.frame } else { seePlus() }", "seePlus()", D + "AFrameIsSent"),
    (COMPOSE, "Monthly.set(named: frame)?.title ?? \"None\"", "\"None\"", W + "FramesAndIdeas"),
    (COMPOSE, "        isSeeingPlus = true\n", "", W + "FramesAndIdeas"),
    (COMPOSE, "isDay: false, isMissing: true), fill: 0.8)", "isDay: false), fill: 0.8)", W + "StartAndInvite"),
    (COMPOSE, "{ step = .words } label", "{ step = .camera } label", D + "TheFirstPhotoAndTheName"),
    (COMPOSE, "text: $name, limit: Limits.name, contentType: .givenName, submit: create)", "text: .constant(name), limit: Limits.name, contentType: .givenName, submit: create)", W + "StartAndInvite"),
    (COMPOSE, ".disabled(tidy(name, limit: Limits.name).isEmpty || model.isBusy)", "", D + "TheFirstPhotoAndTheName"),
    (COMPOSE, ".agreementNote()", "", W + "StartAndInvite"),
    (COMPOSE, "        data = draft.picture\n", "", D + "AnUnfinishedPhotoComesBackWhole"),
    (COMPOSE, "        picture = image\n        words", "        words", D + "AnUnfinishedPhotoComesBackWhole"),
    (COMPOSE, "        words = draft.words\n", "", W + "ClosingTheAppKeepsAnUnfinishedPhoto"),
    (COMPOSE, "        words = draft.words\n        step = .words", "        words = draft.words", W + "ClosingTheAppKeepsAnUnfinishedPhoto"),
    (COMPOSE, "        data = drawn\n", "", D + "ADrawingIsSent"),
    (COMPOSE, "        model.store.saveDraft(drawn, words: words)\n", "", D + "AnUnfinishedPhotoComesBackWhole"),
    (COMPOSE, "            step = .name\n", "            _ = 0\n", W + "StartAndInvite"),
    (COMPOSE, "model.send(data, words: words, frame", "model.send(data, words: \"\", frame", D + "ADrawingIsSent"),
    (COMPOSE, "frame: Monthly.set(named: frame)?.frame)", "frame: nil)", D + "AFrameIsSent"),
    (COMPOSE, "createSpace(name: name, picture: data, words: words)", "createSpace(name: name, picture: data, words: \"\")", W + "StartAndInvite"),
    (COMPOSE, "createSpace(name: name, picture", "createSpace(name: \"\", picture", D + "TheNameThatWasTyped"),
    (COMPOSE, "words: words) { model.sheet = nil } }", "words: words) {} }", W + "StartAndInvite"),
    (COMPOSE, "camera.status == .asking", "camera.status == .unknown", W + "Problems"),
    (COMPOSE, "{ Task { await camera.start() } }.buttonStyle", "{}.buttonStyle", W + "Problems"),
    (COMPOSE, "camera.status == .refused {", "camera.status == .asking {", W + "Problems"),
    (COMPOSE, "Button(\"Send words without a photo\", action: writeOnly)", "Button(\"Send words without a photo\") {}", D + "WithoutACamera"),
    (COMPOSE, "Button(\"Close\", action: close)", "Button(\"Close\") {}", D + "WithoutACamera"),
    (COMPOSE, "Data.self) { picked(data) } else {", "Data.self) { _ = data } else {", D + "PickingAPhoto"),
    (COMPOSE, "WordsCard.picture(isDay: isDay)", "WordsCard.picture(isDay: !isDay)", W + "WordsWithoutAPhoto"),
    (COMPOSE, "{ idea += 1 } label", "{} label", D + "TheNextIdea"),
    (COMPOSE, "Label(ideas[idea % ideas.count]", "Label(ideas[0]", D + "TheNextIdea"),
    (COMPOSE, "Text(isFirst ? \"First photo\" : \"To \\(model.state.partnerInline)\")", "Text(\"First photo\")", D + "TheCameraWithoutPlus"),
    (COMPOSE, "Button(action: close) { Image(systemName: \"xmark\") }", "Button {} label: { Image(systemName: \"xmark\") }", D + "TheCameraWithoutPlus"),
    (COMPOSE, "{ camera.flash.toggle() }", "{}", D + "TheCameraWithoutPlus"),
    (COMPOSE, "if model.hasPlus, !isFirst { ideaButton }", "if !isFirst { ideaButton }", D + "TheCameraWithoutPlus"),
    (COMPOSE, "if model.hasPlus, !isFirst { ideaButton }", "if model.hasPlus { ideaButton }", D + "PlusBeforeTheFirstPhoto"),
    (COMPOSE, "Button(action: writeOnly) {", "Button {} label: {", W + "WordsWithoutAPhoto"),
    (COMPOSE, "await takePhoto() { picked(data) }", "await takePhoto() { _ = data }", W + "SendAnother"),
    (COMPOSE, "min(40, rect.width * 0.2)", "0", W + "SendAnother"),
    # PlusView: the offer
    (PLUS, "if model.hasPlus { owned } else { offer }", "if !model.hasPlus { owned } else { offer }", D + "RestoringWithoutAPurchase"),
    (PLUS, "Button { dismiss() } label: { Image(systemName: \"xmark\") }", "Button {} label: { Image(systemName: \"xmark\") }", W + "FramesAndIdeas"),
    (PLUS, "model.state.partnerIsLeft ? model.state.faces.partner : model.state.faces.me, isDay: true", "model.state.faces.partner, isDay: true", W + "OfferOpensOnceByItself"),
    (PLUS, "Title(isAboutFrames ? \"New each month\" : \"See both of you,\\nside by side\", size: 32)", "Title(\"See both of you,\\nside by side\", size: 32)", W + "FramesAndIdeas"),
    (PLUS, "if isAboutFrames { benefit(", "if !isAboutFrames { benefit(", W + "FramesAndIdeas"),
    (PLUS, "                benefit(\"Side by side, large and Lock Screen widgets\")\n", "", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "\\(Limits.freePhotos)\")", "\\(Limits.words)\")", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "                benefit(\"Old favorites come back on quiet days\")\n", "", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "Button { isSeeingNew = true } label", "Button {} label", D + "RestoringWithoutAPurchase"),
    (PLUS, "if model.plus.couldNotLoad {", "if !model.plus.couldNotLoad {", D + "NoPrices"),
    (PLUS, "{ Task { await model.plus.load() } }", "{}", D + "NoPrices"),
    (PLUS, "if textSize.isAccessibilitySize { VStack(spacing: 10) { plans } } else {", "if !textSize.isAccessibilitySize { VStack(spacing: 10) { plans } } else {", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "Button(plan.button(price ?? \"\"))", "Button(PlusStore.Plan.yearly.button(price ?? \"\"))", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "{ Task { await buy() } }", "{}", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "Text(note ?? price.map(plan.renewal)", "Text(price.map(plan.renewal)", D + "APurchaseThatFailsOrWaits"),
    (PLUS, "price.map(plan.renewal)", "price.map(PlusStore.Plan.yearly.renewal)", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "note == nil ? Color.inkSoft : Color.stop", "note == nil ? Color.stop : Color.inkSoft", D + "RestoringWithoutAPurchase"),
    (PLUS, "{ model.offerWasSeen() }", "{}", D + "TheOfferSeenInSettingsStaysAway"),
    (PLUS, "if await !model.plus.restore()", "if await model.plus.restore()", D + "RestoringWithoutAPurchase"),
    (PLUS, "Button { isReadingTerms = true }", "Button {}", D + "RestoringWithoutAPurchase"),
    (PLUS, "Button { plan = option } label", "Button { plan = .yearly } label", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "Text(option.period)", "Text(PlusStore.Plan.yearly.period)", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "strokeBorder(plan == option ? Color.ink : .line, lineWidth: plan == option ? 3 : 2)", "strokeBorder(plan != option ? Color.ink : .line, lineWidth: plan != option ? 3 : 2)", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, ".accessibilityAddTraits(plan == option ? .isSelected : [])", "", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "model.plus.products[plan]?.displayPrice", "model.plus.products[.yearly]?.displayPrice", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "switch await model.plus.buy(plan)", "switch await model.plus.buy(.yearly)", D + "ThePlanThatWasPickedIsBought"),
    (PLUS, "case .waiting: note = ", "case .waiting: _ = ", D + "APurchaseThatFailsOrWaits"),
    (PLUS, "case .failed: note = ", "case .failed: _ = ", D + "APurchaseThatFailsOrWaits"),
    (PLUS, "let mine = model.state.myPlusUntil != nil", "let mine = model.state.myPlusUntil == nil", D + "PlusPages"),
    (PLUS, "if model.state.couple?.stage == .together {", "if model.state.couple?.stage != .together {", D + "PlusPages"),
    (PLUS, "Button(\"Add the wide widget\") { isAddingWidget = true }", "Button(\"Add the wide widget\") {}", D + "PlusPages"),
    (PLUS, "Button(\"See the newest frame and ideas\") { isSeeingNew = true }", "Button(\"See the newest frame and ideas\") {}", W + "PlusCoversThePartnerWithoutBuying"),
    (PLUS, "if mine { Button(\"Manage", "if !mine { Button(\"Manage", D + "PlusPages"),
    (PLUS, "Button(\"Done\") { dismiss() }", "Button(\"Done\") {}", D + "PlusPages"),
    # AlbumViews: all photos, one photo
    (ALBUM, "state.openPhotos(at: AppClock.now), older", "state.photos, older", W + "MainAndPhotos"),
    (ALBUM, "Button { dismiss() } label: { Image(systemName: \"chevron.backward\")", "Button {} label: { Image(systemName: \"chevron.backward\")", W + "MainAndPhotos"),
    (ALBUM, "state.couple?.partner == nil ? \"Your photos\"", "state.couple?.partner != nil ? \"Your photos\"", W + "MainAndPhotos"),
    (ALBUM, "if !state.photos.isEmpty {\n", "if state.photos.isEmpty {\n", D + "PhotosInTheAlbum"),
    (ALBUM, "Button { isManaging = true }", "Button {}", D + "PhotosInTheAlbum"),
    (ALBUM, "if !pairs.isEmpty { HourPairRow(pairs: pairs) { openedPair = $0 } }", "", W + "SameHour"),
    (ALBUM, "{ openedPair = $0 }", "{ _ in }", W + "SameHour"),
    (ALBUM, "if open.isEmpty { Say(", "if !open.isEmpty { Say(", D + "NoPhotosLeft"),
    (ALBUM, "Button { opened = photo }", "Button {}", D + "PhotosInTheAlbum"),
    (ALBUM, "if older > 0 {", "if older > 1 {", D + "OneOlderPhoto"),
    (ALBUM, "if older > 0 {", "if older >= 0 {", D + "OneOlderPhoto"),
    (ALBUM, "PhotoView(photo: $0) }", "PhotoView(photo: model.state.photos.first ?? $0) }", D + "PhotosInTheAlbum"),
    (ALBUM, "if photo.check == .covered || photo.check == .waiting { CoveredPhoto(id: photo.id, compact: true) }", "if photo.check == .waiting { CoveredPhoto(id: photo.id, compact: true) }", D + "CoveredPhotos"),
    (ALBUM, "photo.fromMe ? String(localized: \"You\") : photo.name", "photo.name", D + "PhotosInTheAlbum"),
    (ALBUM, "words.stamp(photo.sentAt, zone: photo.zone)", "words.stamp(photo.sentAt, zone: TimeZone.current.identifier)", W + "MainAndPhotos"),
    (ALBUM, "size: 16, frame: photo.frame) }", "size: 16) }", W + "FramesAndIdeas"),
    (ALBUM, ".overlay { FrameView(photo.frame) }", "", D + "AFrameIsSent"),
    (ALBUM, "if photo.heartedAt != nil { HeartBadge()", "if photo.heartedAt == nil { HeartBadge()", W + "MainAndPhotos"),
    (ALBUM, ".aspectRatio(1.04, contentMode: .fit)", ".aspectRatio(1.4, contentMode: .fit)", W + "MainAndPhotos"),
    (ALBUM, ".clipShape(RoundedRectangle(cornerRadius: 30))", ".clipped()", W + "MainAndPhotos"),
    (ALBUM, "Text(count == 1 ? \"1 older photo\"", "Text(count != 1 ? \"1 older photo\"", D + "OneOlderPhoto"),
    (ALBUM, "Plus opens it.\" :", "Plus opens them.\" :", D + "OneOlderPhoto"),
    (ALBUM, "Button(\"See Plus\") { isSeeingPlus = true }", "Button(\"See Plus\") {}", D + "OneOlderPhoto"),
    (ALBUM, "let photo = model.current(photo)\n", "let photo = photo\n", W + "CoveredPhoto"),
    (ALBUM, "let isCovered = photo.check == .covered || photo.check == .waiting", "let isCovered = photo.check == .waiting", W + "CoveredPhoto"),
    (ALBUM, "PhotoWords(words: photo.words, detail: from(", "PhotoWords(words: \"\", detail: from(", W + "MainAndPhotos"),
    (ALBUM, "words.stampThere(photo.sentAt, zone: photo.zone)", "words.stamp(photo.sentAt, zone: photo.zone)", W + "MainAndPhotos"),
    (ALBUM, "Button(action: close) { Image(systemName: \"xmark\") }", "Button {} label: { Image(systemName: \"xmark\") }", D + "PhotosInTheAlbum"),
    (ALBUM, "if !isCovered { HeartOnPhoto", "if isCovered { HeartOnPhoto", W + "CoveredPhoto"),
    (ALBUM, "if let close { close() } else { model.firstPhoto = nil }", "_ = 0", D + "CoveredPhotos"),
    (ALBUM, "{ model.uncover(photo) }", "{}", W + "CoveredPhoto"),
    (ALBUM, "if !photo.fromMe { Button(\"Report", "if photo.fromMe { Button(\"Report", D + "PhotosInTheAlbum"),
    (ALBUM, "{ isReporting = true }", "{}", W + "ReportAndBlock"),
    (ALBUM, "{ model.heartsWereSeen() }", "{}", W + "HeartFromYourPerson"),
    (ALBUM, "photo.fromMe ? String(localized: \"From you, \\(time)\")", "!photo.fromMe ? String(localized: \"From you, \\(time)\")", W + "MainAndPhotos"),
    (ALBUM, "(0.8...1.25).contains(stretch)", "stretch < 0", W + "MainAndPhotos"),
    (ALBUM, "(0.8...1.25).contains(stretch)", "stretch > 0", D + "PhotosInTheAlbum"),
    (ALBUM, "model.store.photoFile(id)", "model.store.smallFile(id)", D + "PhotosAreSharp"),
    (ALBUM, "action: startSaving)", "action: {})", D + "SavingToPhotos"),
    (ALBUM, ".disabled(saved)", "", D + "SavingToPhotos"),
    (ALBUM, "Button(\"Delete\") { isDeleting = true }", "Button(\"Delete\") {}", W + "MainAndPhotos"),
    (ALBUM, "                model.delete(photo)\n", "", D + "DeletingAfterItEnded"),
    (ALBUM, "                model.delete(photo)\n                dismiss()\n", "                model.delete(photo)\n", D + "DeletingAfterItEnded"),
    (ALBUM, "Button(\"Continue\") { Task { await save() } }", "Button(\"Continue\") {}", D + "SavingToPhotos"),
    (ALBUM, "model.state.isOnBothPhones(photo)", "!model.state.isOnBothPhones(photo)", D + "DeletingAfterItEnded"),
    (ALBUM, "== .notDetermined { isExplaining = true }", "!= .notDetermined { isExplaining = true }", D + "SavingToPhotos"),
    (ALBUM, "{ cannotSave = true; return }", "{ return }", D + "SavingToPhotos"),
    (ALBUM, "            saved = true\n", "", D + "SavingToPhotos"),
    # MainView
    (MAIN, "TimeWords(now: AppClock.now, here: .current)", "TimeWords(now: AppClock.now.addingTimeInterval(43200), here: .current)", W + "MainAndPhotos"),
    (MAIN, "let latest = state.latestFromPartner", "let latest = state.photos.last", W + "MainAndPhotos"),
    (MAIN, "$0.theirs.id == latest?.id", "$0.theirs.id != latest?.id", W + "SameHour"),
    (MAIN, "space.size.height * 0.42", "space.size.height * 0.36", W + "MainAndPhotos"),
    (MAIN, "FaceToFace(left: halves.left, right: halves.right, fill: 0.68)", "FaceToFace(left: halves.right, right: halves.left, fill: 0.68)", W + "MainAndPhotos"),
    (MAIN, "space.safeAreaInsets.top + 4)", "0)", W + "MainAndPhotos"),
    (MAIN, "if let latest { HeartOnPhoto(photo: latest).padding(18) }", "", W + "MainAndPhotos"),
    (MAIN, "if note == nil, let hearted = state.newHeart", "if note != nil, let hearted = state.newHeart", W + "HeartFromYourPerson"),
    (MAIN, "{ model.sheet = .photo(hearted) }", "{}", W + "HeartFromYourPerson"),
    (MAIN, "else if note == nil, let pair {", "else if note != nil, let pair {", W + "SameHour"),
    (MAIN, "{ model.sheet = .pair(pair) }", "{}", W + "SameHour"),
    (MAIN, "if let note { Text(note)", "if let note, note.isEmpty { Text(note)", W + "Problems"),
    (MAIN, "{ model.sheet = .album }", "{}", W + "SameHour"),
    (MAIN, "{ model.sheet = .compose }", "{}", W + "SendAnother"),
    (MAIN, "{ model.sheet = .settings }", "{}", W + "ANewName"),
    (MAIN, "if model.isExample { ExampleBar() }", "if !model.isExample { ExampleBar() }", W + "ExamplePartner"),
    (MAIN, "guard old == .compose, new == nil, model.hasJustSent else", "guard old == .compose, new == nil else", D + "TheRatingQuestion"),
    (MAIN, "model.hasJustSent = false", "_ = 0", D + "OneOfferPerPhoto"),
    (MAIN, "model.state.isRatingDue(askedAt: model.askedForRatingAt)", "!model.state.isRatingDue(askedAt: model.askedForRatingAt)", D + "TheRatingQuestion"),
    (MAIN, "                requestReview()\n", "", D + "TheRatingQuestion"),
    (MAIN, "Task { await model.showOfferOnce() }", "_ = 0", W + "OfferOpensOnceByItself"),
    (MAIN, "model.isOffline ? model.state.waitingNote : nil", "model.state.waitingNote", D + "NoNoteWhileSending"),
    (MAIN, "zone: words.here.identifier, isRight: model.state.partnerIsLeft", "zone: words.here.identifier, isRight: !model.state.partnerIsLeft", W + "MainAndPhotos"),
    (MAIN, "zone: model.state.couple?.partner?.zone", "zone: words.here.identifier", W + "MainAndPhotos"),
    (MAIN, "if model.state.partnerIsLeft { them } else { you }", "you", D + "TheirSideOfTheScreen"),
    (MAIN, "            DaysTogether()\n", "", W + "TogetherSince"),
    (MAIN, "{ model.sheet = .photo(photo) }", "{}", W + "CoveredPhoto"),
    (MAIN, "if photo.check == .covered || photo.check == .waiting {", "if photo.check == .waiting {", D + "CoveredPhotos"),
    (MAIN, "zone: photo.zone))\"), frame: photo.frame)", "zone: photo.zone))\"))", W + "FramesAndIdeas"),
    (MAIN, "words.stampThere(photo.sentAt, zone: photo.zone)", "words.stampThere(photo.sentAt, zone: words.here.identifier)", W + "MainAndPhotos"),
    (MAIN, ".overlay { FrameView(photo.frame) }", "", W + "FramesAndIdeas"),
    (MAIN, "Title(\"Nothing here yet\", size: 26)", "Title(\"\", size: 26)", D + "NoPhotosLeft"),
    # SettingsView
    (SETTINGS, "PageTop(\"Settings\") { dismiss() }", "PageTop(\"Settings\") {}", W + "TogetherSince"),
    (SETTINGS, "FaceToFace(left: halves.left, right: halves.right, fill: 0.86)", "FaceToFace(left: halves.right, right: halves.left, fill: 0.86)", W + "SettingsStopAndBlock"),
    (SETTINGS, "name = couple.me.name; isRenaming = true", "isRenaming = true", D + "TheNameToChange"),
    (SETTINGS, "if together {\n", "if !together {\n", D + "SettingsWhileWaiting"),
    (SETTINGS, "state.couple?.since.flatMap", "Optional<String>.none.flatMap", D + "SettingsDetails"),
    (SETTINGS, "{ page = .together }", "{}", W + "TogetherSince"),
    (SETTINGS, "{ page = .faces }", "{}", D + "SettingsDetails"),
    (SETTINGS, "(together ? String(localized: \"Both of you\") : String(localized: \"On\"))", "String(localized: \"On\")", D + "PlusPages"),
    (SETTINGS, "{ page = .plus }", "{}", D + "PlusPages"),
    (SETTINGS, "{ page = .new }", "{}", D + "RestoringWithoutAPurchase"),
    (SETTINGS, "model.alertsAreOn ? String(localized: \"On\") : String(localized: \"Off\")", "String(localized: \"On\")", W + "Problems"),
    (SETTINGS, "if model.hasPlus {\n", "if !model.hasPlus {\n", D + "PlusPages"),
    (SETTINGS, "set: { model.setReplay($0) }", "set: { _ in }", D + "PlusPages"),
    (SETTINGS, "{ page = .widget }", "{}", D + "SettingsDetails"),
    (SETTINGS, "if state.myPlusUntil != nil {", "if state.myPlusUntil == nil {", D + "PlusPages"),
    (SETTINGS, "await model.plus.restore() ?", "await !model.plus.restore() ?", D + "RestoringWithoutAPurchase"),
    (SETTINGS, "if !state.photos.isEmpty { row", "if state.photos.isEmpty { row", D + "NoPhotosLeft"),
    (SETTINGS, "{ page = .photos }", "{}", D + "NoPhotosLeft"),
    (SETTINGS, "{ sendFeedback() }", "{}", D + "SettingsDetails"),
    (SETTINGS, "row(\"Contact us\") { page = .contact }", "row(\"Contact us\") {}", W + "SettingsStopAndBlock"),
    (SETTINGS, "{ page = .legal }", "{}", W + "SettingsStopAndBlock"),
    (SETTINGS, "if !state.blocked.isEmpty {", "if state.blocked.isEmpty {", D + "SettingsDetails"),
    (SETTINGS, "\"\\(state.blocked.count)\"", "\"\"", D + "SettingsDetails"),
    (SETTINGS, "together ? \"Stop sharing\"", "!together ? \"Stop sharing\"", D + "SettingsWhileWaiting"),
    (SETTINGS, "{ page = .stop }", "{}", D + "SettingsWhileWaiting"),
    (SETTINGS, "{ page = .block }", "{}", D + "SettingsDetails"),
    (SETTINGS, "{ model.rename(name) }", "{}", W + "ANewName"),
    (SETTINGS, ".foregroundStyle(look == .dark ? Color.white : .black)\n                .environment(\\.colorScheme, look)", "", W + "ANewName"),
    (SETTINGS, "UIApplication.shared.open(url) { if !$0 { page = .contact } }", "UIApplication.shared.open(url)", D + "SettingsDetails"),
    (SETTINGS, ".foregroundStyle(color)", ".foregroundStyle(Color.ink)", D + "SettingsWhileWaiting"),
    (SETTINGS, "HStack { Text(title).lineLimit(1); Spacer(); detail }", "HStack { Text(title).lineLimit(1); Spacer() }", D + "SettingsDetails"),
    (SETTINGS, "if !value.isEmpty { detail }", "", W + "LargestText"),
    (SETTINGS, "Button(action: close) {", "Button {} label: {", D + "SettingsDetails"),
    (SETTINGS, "Faces(me: $0, partner: state.faces.partner)", "Faces(me: state.faces.me, partner: $0)", D + "SettingsDetails"),
    (SETTINGS, "Faces(me: state.faces.me, partner: $0)", "Faces(me: $0, partner: state.faces.partner)", D + "SettingsDetails"),
    (SETTINGS, "FaceToFace(left: halves.left.missing(false), right: halves.right.missing(false), fill: 0.84)", "FaceToFace(left: halves.right.missing(false), right: halves.left.missing(false), fill: 0.84)", D + "SettingsDetails"),
    # The page to cancel the plan
    (SETTINGS, "{ model.plus.manage() }", "{}", D + "CancellingAlwaysOpensAPage"),
    (PLUS, "{ model.plus.manage() }", "{}", D + "CancellingAlwaysOpensAPage"),
    (STORE, "> 3 { UIApplication.shared.open(AppInfo.applePlans) }", "> 3 {}", D + "CancellingAlwaysOpensAPage"),
    (STORE, "                await UIApplication.shared.open(AppInfo.applePlans)\n", "", D + "CancellingAlwaysOpensAPage"),
    # Only noticed on an iPhone SE, where the answer is below the edge
    (PLUS, ", news: note)", ")", D + "APurchaseThatFailsOrWaits"),
]


def xcodebuild(minutes, *rest, quiet=True):
    command = ["xcodebuild", "-project", "Sill.xcodeproj", "-scheme", "Sill", "-derivedDataPath", "build", "-destination", f"platform=iOS Simulator,id={sys.argv[1]}",
               "CODE_SIGNING_ALLOWED=NO", *(["-quiet"] if quiet else []), *rest]
    try:
        run = subprocess.run(command, capture_output=True, text=True, timeout=minutes * 60)
        return run.returncode, run.stdout + run.stderr
    except subprocess.TimeoutExpired:
        return 1, "error: took too long"


def main():
    end = time.time() + 5.4 * 3600  # GitHub stops the Mac at 5 hours 50 minutes, and then the results are gone.
    asked = sys.argv[2] if len(sys.argv) > 2 else "1/1"
    if "/" in asked:
        part, of = map(int, asked.split("/"))
        mine = list(enumerate(BREAKS, 1))[part - 1::of]
    else:
        mine = [(int(number), BREAKS[int(number) - 1]) for number in asked.replace(",", " ").split()]
    # A test that fails on the unbroken code says nothing about a break.
    failed, log = xcodebuild(10, "build-for-testing")
    if failed: sys.exit("The unbroken code does not build.\n" + log[-3000:])
    broken = set()
    for test in sorted({entry[-1] for _, entry in mine}):
        if xcodebuild(8, f"-only-testing:{test}", "test-without-building")[0] and xcodebuild(8, f"-only-testing:{test}", "test-without-building")[0]:
            broken.add(test)
            print(f"FAILS ANYWAY {test}", flush=True)
    counts = {"FAILS ANYWAY": 0, "NOTICED": 0, "MISSED": 0, "DOES NOT BUILD": 0}
    for number, (path, was, now, test) in mine:
        if time.time() > end: sys.exit(f"Out of time before number {number}. {counts}")
        if test in broken:
            counts["FAILS ANYWAY"] += 1
            continue
        start, original = time.time(), open(path, encoding="utf-8").read()
        open(path, "w", encoding="utf-8").write(original.replace(was, now, 1))
        try:
            failed, log = xcodebuild(10, "build-for-testing")
            if failed: result = "DOES NOT BUILD"
            else:
                failed, log = xcodebuild(8, f"-only-testing:{test}", "test-without-building", quiet=False)
                result = "NOTICED" if failed else "MISSED"
        finally:
            open(path, "w", encoding="utf-8").write(original)
        counts[result] += 1
        why = next((line.split("error:", 1)[1].strip()[:260] for line in log.split("\n") if "error:" in line), "")
        print(f"{result} {number} {path} by {test.split('/', 1)[1]} ({time.time() - start:.0f} s)\n  was {was.strip()!r}\n  now {now.strip()!r}\n  {why}", flush=True)
    print(counts, flush=True)


if __name__ == "__main__": main()
