# What the app promises, and what proves it (gate 1)

Rules tests run anywhere with `swift test`. App and screen tests run on a Mac. "Phone" means only two real iPhones can prove it (`docs/iphone-test.md`).

## Why someone comes back next week

Their person's newest photo is on their own Home Screen, and answering it takes three taps. (Rule 52. It holds without a notification, because the photo changes by itself.)

## Promises

| Promise | Proved by |
| --- | --- |
| Your photo shows up on their Home Screen, theirs on yours | `testInviteJoinAndAnswer`. Real iCloud, and how long it takes: phone |
| Free: unlimited photos both ways | `testAnyOrderEndsTheSame`, `testFiveThousandPhotosStayQuick`. No code counts sent photos |
| Free opens the newest 20. Older ones stay on the phone | `testFreeOpensTheNewestTwenty`, `testMainAndPhotos` |
| Up to 30 letters on a photo | `testLongWordsAreCutOnArrival`, `testTidy` |
| Same hour: a photo from each of you, taken within 45 minutes of the same clock time and less than a day apart, shown together. Free, among the photos that are open | `testSameHourPairsPhotosOnTheirOwnClocks`, `testSameHourAcrossMidnightAndAtTheLimit`, `testSameHourUsesEachPhotoOnceAndTheClosest`, `testSameHourLeavesOutCoveredClosedAndEarlierPhotos`, `testSameHour` |
| Draw on a photo, in four colors, with undo. Free | `testDrawingEndsUpInThePicture`, `testDrawOnAPhoto`. The lines become part of the photo, so nothing new is stored |
| An example partner: anyone can try sending, the answer, Same hour, the other side, reporting and the widgets alone. Nothing is sent, and nothing stays but a plan someone bought there | `testTheExampleAlwaysHasAPair`, `testTheExampleAnswersAndKeepsToItself`, `testWidgetsShowTheExampleOnlyWhileItIsOpen`, `testExamplePartner`, `testPlusBoughtInTheExampleStaysOn`. The widgets on a real Home Screen: phone |
| A heart: one tap on a photo you got, one more takes it back. Free. It says only that it is waiting for a signal, never that they saw it | `testAHeartArrivesOnceAndCanBeTakenBack`, `testHeartsOnANewPhoneAreNotNews`, `testAWrongHeartIsIgnored`, `testAHeartTappedDuringASyncIsSentToo`, `testHeartFromYourPerson`, `testMainAndPhotos`. The alert: phone |
| Together since: a date either person can set, change or remove, with a day count in the app. Free, no widget | `testEitherPersonCanSetChangeAndRemoveTheDate`, `testTheDateGoesWithTheCouple`, `testDaysTogether`, `testTogetherSince` |
| Words without a photo, on a painted sky. Free | `testWordsWithoutAPhotoAreAPictureLikeAnyOther`, `testWordsWithoutAPhoto` |
| Times are the sender's local time | `testTimesAreInTheSendersZone`, `testClockChangesMidnightAndTravel` |
| The invite works once, for one person | iCloud enforces it: phone |
| No account | There is no sign-up screen: `testStartAndInvite`, `testJoin` |
| Without a signal a photo waits and sends itself | `testNoSignalThenSendsItselfInOrder`, `testProblems` |
| Delete takes a photo off both phones | `testDeleteReachesBothPhones` |
| Closing the app loses nothing | `testDraftSurvivesClosing`, `testClosingTheAppKeepsAnUnfinishedPhoto`, `testDamagedFileFallsBackToTheLastGoodOne` |
| Older copies leave iCloud once both phones have them | `testOldPhotosLeaveICloudButStayOnBothPhones` |
| Location and camera details are removed before sending | `testLocationIsRemoved` |
| We run no server and can't see photos | The only address the app talks to is Apple's. A report is the one exception, and the screen says so |
| Stop sharing works at once, and both keep what they have | `testStoppingOffline`, `testGuestLeavingClearsTheSpace`, `testStopSharing` |
| A blocked person can't join again, even with a new link | `testBlockedPersonCannotJoinAgain`, `testBlockedPersonUsingANewLinkGetsNothing`. Old links with real accounts: phone |
| We don't say that you blocked them | `testPartnerLeaving`: stopping and blocking look the same |
| A report sends the photo, its words, the reason and two codes | `PhotoReport` has nothing else. `testReportAndBlock` |
| Flagged photos stay covered and off every widget | `testFlaggedPhotoIsCoveredAndStaysOffTheWidget`, `testWidgetNeverShowsFlaggedOrUncheckedPhotos`, `testCoveredPhoto` |
| Whether a photo was flagged never leaves the phone | Nothing in `LiveCloud.swift` writes `check` |
| One payment covers both people while they share | `testPlusCoversBothUntilTheyStop`, `testPlusCoversThePartnerWithoutBuying` |
| Plus: side by side, large and Lock Screen widgets | Real widgets on a Home Screen: phone |
| Plus: old favorites come back on quiet days | `testReplayNeedsPlusAndAQuietDay` |
| Plus: 1 new photo frame and 10 new photo ideas every month | A real update every month, nothing locked by date. The app shows only what its version contains: `testEveryMonthIsComplete`, `testEveryFrameIsDrawn`, `testFramesAndIdeas`. The next months wait in `Later/`: `testTheNextTwoMonthsAreReady`, and `scripts/preflight.sh` refuses a release with fewer than two waiting |
| Sent photos keep their frames, also after Plus ends, and both people see them | The frame is saved with the photo: `testInviteJoinAndAnswer`, `testAFrameFromANewerVersionIsHarmless`. Save to Photos saves the plain photo |
| $14.99 a year or $1.99 a month, from Apple, no trial | `testPricesComeFromApple` |
| Renews until cancelled, then locks again without losing photos | `testRenewalMovesTheEndDate`, `testExpiryLocksAgain`, `testPlusEndingChangesTheWidgetOnTime` |
| The offer opens by itself once ever, after the first photo sent back has arrived. Never for a pair that already has Plus, and never together with Apple's rating or permission questions | `testTheOfferOpensByItselfOnlyOnceAndOnlyAfterPhotosWentBothWays`, `testOfferOpensOnceByItself` |
| Restore works, and says so when there is nothing | `testRestoreFindsAPurchaseAndSaysWhenThereIsNone` |
| Widgets keep their pictures in the Clear and Tinted Home Screen looks | `testTheSkyIsLeftOutWhenIOSPaintsTheWidgetWhite`, `testEveryWidgetPictureKeepsItsColors`. How it looks: phone |
| Everyone can save a copy of all photos, or delete them all, free, with or without a partner | `testExportHasEverythingAndIsFree`, `testDeletingEverything`, `testCopyingAndDeletingAllPhotos` |
| An update never loses photos, the couple or settings | `testFilesFromEveryVersionStillOpen`, `testAnUpdateFetchesAgainWithoutDoublesOrLosses` |
| Traveling never moves a photo to another day | Only the exact moment and its time zone are saved, never a bare date. The together-since date is the opposite on purpose: a plain day, so it is the same day everywhere. `testClockChangesMidnightAndTravel` |
| Widgets never show a price or an upgrade message | The widget code has no such words. Looks: phone |

## Payments going wrong

Cancel `testCancelling`, `testCancelledPurchaseIsCalm`. Failed `testFailedPayment`. Parent approval `testAskToBuyApproved`, `testAskToBuyDeclined`. Interrupted `testInterruptedPurchaseFinishesOnce`. Refund `testRefundLocksAgain`. Failed card `testFailedCardKeepsPlusDuringApplesGracePeriod`, `testFailedCardEndsPlusWithoutAGracePeriod`. Subscribing again after a plan ended `testSubscribingAgainAfterEitherPlanEnded`. Store out of reach `testStoreOutOfReach`.

## Limits

| Limit | At it | One past it |
| --- | --- | --- |
| 20 open photos, free | All 20 open | The 21st closes under "older photos". Nothing is deleted, and Plus opens it |
| 30 letters | Accepted | Typing stops |
| 20 letters in a name | Accepted | Typing stops |
| 2 people | Sharing | A second invite says to stop sharing first |

## Every step, and why it exists

First photo to a sent invite, 6 taps and one name:

| Step | Why |
| --- | --- |
| Take the first photo | Says what the app does. iCloud is checked here, so no photo is taken that can't be sent |
| Camera permission | A short page with Continue, then Apple's question: `testProblems` |
| Shutter | The photo |
| Words, then Next | Optional. The words are what the Lock Screen shows |
| First name, then Next | They need to know who it is from. Asked once, ever |
| Send the invite | Opens Apple's share sheet |

The first result for the sender takes one tap more than the target of 5, because the invite itself needs a tap and a choice of app. Nothing else can go.

Joining: tap the link, type a name, tap Join. The photo opens.

Once ever, two seconds after a photo they sent has arrived, with the partner's photo on the main screen: the Plus offer opens. Close is there at once and leads back to the photo. It exists so people learn what Plus is before they need it (owner's decision, December 24, 2026).

An ordinary day: open the app, Show … your day, shutter, Send: 3 taps after opening. Seeing a new photo takes none.
