import XCTest
import UIKit

final class PrivateMomentsUITests: XCTestCase {
    private var importRecoveryCount = 0
    private let rotationNote = "Rotation draft\nKeep every line"
    private let liveJournalNote = "A quiet first line\nThe second line stays"
    private let liveJournalTag = "A quiet walk with tea and a notebook"
    private enum BackupSelectionResult {
        case delivered
        case pendingDelivery
        case unavailablePicker(XCUICoordinate)
        case failed
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
        importRecoveryCount = 0
    }

    override func tearDownWithError() throws {
        let app = XCUIApplication()
        if app.state != .notRunning {
            // A failed picker assertion must not leave a remote system window
            // covering the next test's freshly launched journal.
            if app.collectionViews["File View"].exists,
               let cancel = nativeControl(["Cancel", "取消"], app: app) { cancel.tap() }
            app.terminate()
        }
        XCUIDevice.shared.orientation = .portrait
    }

    func testLargeJournalInteractionBaseline() throws {
        let app = makeApp()
        let arguments = app.launchArguments
        app.launchArguments.append("-pm-ui-test-performance-fixture")
        app.launch()
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 30))
        selectTab("Timeline", "时间线", language: "en", app: app)
        let count = app.staticTexts["timeline.resultCount"]
        let fullCountLabels = ["1,000 moments", "1000 moments"]
        XCTAssertTrue(fullCountLabels.contains(count.label), "Unexpected fixture count: \(count.label)")
        app.terminate()
        app.launchArguments = arguments + ["-pm-ui-test-performance-trace"]

        // Seed setup and termination stay outside the recorded launch time.
        // UI measurements include XCTest events and accessibility polling.
        for sample in 1...3 {
            let launchStarted = ProcessInfo.processInfo.systemUptime
            app.launch()
            XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 30))
            print("Performance UI count=1000 sample=\(sample) launchReadySeconds=\(ProcessInfo.processInfo.systemUptime - launchStarted)")

            selectTab("Timeline", "时间线", language: "en", app: app)
            XCTAssertTrue(fullCountLabels.contains(count.label), "Unexpected fixture count: \(count.label)")
            let rows = app.buttons.matching(identifier: "moment.row")
            let firstRow = rows.firstMatch
            XCTAssertTrue(firstRow.isHittable)
            let firstFrame = firstRow.frame
            let firstLabel = firstRow.label
            let scroll = app.scrollViews.firstMatch
            let scrollStarted = ProcessInfo.processInfo.systemUptime
            scroll.swipeUp()
            let visibleRow = try XCTUnwrap(rows.allElementsBoundByIndex.first(where: \.isHittable))
            XCTAssertTrue(visibleRow.label != firstLabel || visibleRow.frame != firstFrame,
                          "A scroll sample must move a result or expose another result.")
            print("Performance UI count=1000 sample=\(sample) scrollGestureSeconds=\(ProcessInfo.processInfo.systemUptime - scrollStarted)")
            let search = revealTimelineSearch(in: app)
            search.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
            let searchStarted = ProcessInfo.processInfo.systemUptime
            search.typeText("baseline-target")
            let matching = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in count.label == "1 moment" },
                                                       object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [matching], timeout: 15), .completed)
            XCTAssertEqual(search.value as? String, "baseline-target")
            print("Performance UI count=1000 sample=\(sample) searchTypingToMatchSeconds=\(ProcessInfo.processInfo.systemUptime - searchStarted)")
            let submitStarted = ProcessInfo.processInfo.systemUptime
            guard submitTimelineSearch(language: "en", app: app) else { return }
            let rowRevealed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                !app.keyboards.firstMatch.exists && rows.firstMatch.isHittable
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [rowRevealed], timeout: 15), .completed)
            XCTAssertEqual(count.label, "1 moment")
            XCTAssertEqual(search.value as? String, "baseline-target")
            print("Performance UI count=1000 sample=\(sample) searchSubmitToRowSeconds=\(ProcessInfo.processInfo.systemUptime - submitStarted)")
            app.terminate()
        }
    }

    func testTimelineSearchReflectsEditAndDeletion() {
        let app = makeApp()
        app.launch()
        tap(app.buttons["today.addRecord"], in: app)
        tap(app.buttons["recap.saveToolbar"], in: app)
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
        selectTab("Timeline", "时间线", language: "en", app: app)

        let result = app.buttons.matching(identifier: "moment.row").firstMatch
        let total = app.staticTexts["timeline.resultCount"]
        func assertCount(_ count: String, for query: String) {
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                !app.keyboards.firstMatch.exists && total.exists && total.label == count
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 10), .completed, "Search result for \(query)")
        }

        func searchFor(_ query: String, count: String) {
            let clear = app.buttons["timeline.clearFilters"]
            if clear.exists { tap(clear, in: app) }
            let field = revealTimelineSearch(in: app)
            tap(field, in: app)
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
            field.typeText(query)
            XCTAssertEqual(field.value as? String, query)
            guard submitTimelineSearch(language: "en", app: app) else { return }
            assertCount(count, for: query)
        }

        func assertAfterReturning(query: String, count: String) {
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
            let field = app.searchFields.firstMatch
            if field.exists, field.value as? String == query {
                assertCount(count, for: query)
            } else {
                searchFor(query, count: count)
            }
        }

        searchFor("Calm", count: "1 moment")
        tap(result, in: app)
        tap(app.buttons["detail.edit"], in: app)
        tap(app.buttons["recap.mood.Happy"], in: app)
        tap(app.buttons["recap.saveToolbar"], in: app)
        XCTAssertTrue(app.staticTexts["Happy"].waitForExistence(timeout: 10))
        goBack(app)
        assertAfterReturning(query: "Calm", count: "0 moments")
        XCTAssertFalse(result.exists)
        searchFor("Happy", count: "1 moment")
        tap(result, in: app)
        tap(app.buttons["detail.delete"], in: app)
        tap(app.buttons["Delete moment"], in: app)
        assertAfterReturning(query: "Happy", count: "0 moments")
        XCTAssertFalse(result.exists)
    }

    func testFavoriteCanBeFoundWithSearchAfterRelaunch() {
        for language in ["en", "zh-Hans"] {
            let app = makeApp(language: language)
            app.launch()
            for mood in ["Calm", "Happy"] {
                tap(app.buttons["today.addRecord"], in: app)
                let moodChoice = app.buttons["recap.mood.\(mood)"]
                revealFully(from: moodChoice, through: moodChoice, in: app)
                moodChoice.tap()
                XCTAssertTrue(moodChoice.isSelected)
                if mood == "Happy" {
                    let note = app.textViews["recap.note"]
                    tap(note, in: app)
                    note.typeText("Made tea at home.\nTook a moment to sit.")
                    dismissRecapKeyboard(language: language, app: app)
                }
                tap(app.buttons["recap.saveToolbar"], in: app)
                XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
            }
            selectTab("Timeline", "时间线", language: language, app: app)
            let rows = app.buttons.matching(identifier: "moment.row")
            let happy = language == "en" ? "Happy" : "愉悦"
            let happyRow = rows.matching(NSPredicate(format: "label CONTAINS %@", happy)).firstMatch
            tap(happyRow, in: app)
            XCTAssertTrue(app.staticTexts[happy].exists)
            let bookmark = app.buttons["detail.favorite"]
            XCTAssertTrue(bookmark.waitForExistence(timeout: 5), "A saved moment can be bookmarked from detail.")
            XCTAssertEqual(bookmark.label, language == "en" ? "Add to favorites" : "添加收藏")
            tap(bookmark, in: app)
            XCTAssertEqual(bookmark.label, language == "en" ? "Remove from favorites" : "取消收藏")
            capture("Favorite-detail-\(language)", app, stableSurface: bookmark)

            app.terminate()
            app.launch()
            selectTab("Timeline", "时间线", language: language, app: app)
            tap(app.buttons["timeline.favorites"], in: app)
            let total = app.staticTexts["timeline.resultCount"]
            XCTAssertEqual(total.label, language == "en" ? "1 moment" : "1 条记录")
            capture("Favorite-timeline-\(language)", app, stableSurface: total)
            let search = revealTimelineSearch(in: app)
            tap(search, in: app)
            search.typeText("Happy")
            XCTAssertEqual(search.value as? String, "Happy")
            guard submitTimelineSearch(language: language, app: app) else { return }
            XCTAssertEqual(total.label, language == "en" ? "1 moment" : "1 条记录")
            tap(rows.firstMatch, in: app)
            XCTAssertEqual(bookmark.label, language == "en" ? "Remove from favorites" : "取消收藏")
            let savedNote = app.staticTexts["detail.note"]
            reveal(savedNote, in: app)
            XCTAssertEqual(savedNote.label, "Made tea at home.\nTook a moment to sit.")
            capture("Reading-note-\(language)", app, stableSurface: savedNote)
            tap(app.buttons["detail.editToolbar"], in: app)
            XCTAssertTrue(app.textViews["recap.note"].exists)
            tap(app.buttons["recap.cancel"], in: app)
            XCTAssertEqual(bookmark.label, language == "en" ? "Remove from favorites" : "取消收藏")
            tap(bookmark, in: app)
            goBack(app)
            XCTAssertEqual(total.label, language == "en" ? "0 moments" : "0 条记录")
            tap(app.buttons["timeline.clearFilters"], in: app)
            XCTAssertEqual(total.label, language == "en" ? "2 moments" : "2 条记录")
            app.terminate()
        }
    }

    func testTimelineDateAndTagFiltersCombineAndSurviveNavigation() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launchEnvironment["PM_UI_TEST_READING_NOTE"] = "Synthetic note for timeline filtering."
            app.launch()
            let usesAccessibilityLayout = app.buttons["today.weekMenu"].exists
            selectTab("Timeline", "时间线", language: language, app: app)
            let count = app.staticTexts["timeline.resultCount"]
            let advanced = app.buttons["timeline.dateAndTag"]
            let apply = app.buttons["timeline.dateAndTag.apply"]
            let tags = app.buttons["timeline.tagFilter"]
            let connected = app.buttons["timeline.tags.option.Connected"]
            let relaxed = app.buttons["timeline.tags.option.Relaxed"]
            let matchAny = app.buttons["timeline.tags.mode.any"]
            let matchAll = app.buttons["timeline.tags.mode.all"]
            let tagsDone = app.buttons["timeline.tags.done"]
            let range = app.buttons["timeline.dateRange.enabled"]
            let startDate = app.descendants(matching: .any).matching(identifier: "timeline.dateRange.start").firstMatch
            tap(advanced, in: app)
            tap(tags, in: app)
            guard matchAny.waitForExistence(timeout: 5) else {
                captureFailure("Tag-filter-multiple-options-unavailable-\(language)", app)
                return XCTFail("The tag filter must keep a picker open for multiple selections and expose the match mode.")
            }
            XCTAssertTrue(matchAll.isSelected, "Match all is the default for a new selection.")
            tap(matchAny, in: app)
            tap(connected, in: app)
            XCTAssertTrue(connected.isSelected)
            tap(relaxed, in: app)
            XCTAssertTrue(relaxed.isSelected)
            capture("Tag-filter-options-\(language)", app, stableSurface: relaxed)
            tap(tagsDone, in: app)
            tap(apply, in: app)
            XCTAssertEqual(count.label, english ? "2 moments" : "2 条记录")

            tap(advanced, in: app)
            tap(tags, in: app)
            XCTAssertTrue(matchAny.isSelected)
            tap(matchAll, in: app)
            // Form loads rows as they come into view at accessibility sizes.
            reveal(connected, in: app)
            XCTAssertTrue(connected.isSelected)
            reveal(relaxed, in: app)
            XCTAssertTrue(relaxed.isSelected)
            tap(tagsDone, in: app)
            tap(apply, in: app)
            XCTAssertEqual(count.label, english ? "0 moments" : "0 条记录")
            let noMatches = app.staticTexts[english ? "No matching moments" : "没有找到匹配记录"]
            reveal(noMatches, in: app)
            capture("Tag-filter-no-match-\(language)", app, stableSurface: noMatches)

            tap(advanced, in: app)
            tap(tags, in: app)
            reveal(connected, in: app)
            XCTAssertTrue(connected.isSelected)
            tap(relaxed, in: app)
            XCTAssertFalse(relaxed.isSelected)
            tap(tagsDone, in: app)
            tap(apply, in: app)
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")

            tap(advanced, in: app)
            tap(range, in: app)
            guard startDate.waitForExistence(timeout: 5) else {
                captureFailure("Timeline-date-range-did-not-open-\(language)", app)
                return XCTFail("One tap must show the dates before applying the filter.")
            }
            if usesAccessibilityLayout {
                let dateRows = [app.buttons["timeline.dateRange.start"], app.buttons["timeline.dateRange.end"]]
                let window = app.windows.firstMatch.frame
                for row in dateRows {
                    guard row.exists else { return XCTFail("Dates need a full-width action at accessibility sizes.") }
                    revealFully(from: row, through: row, in: app)
                    XCTAssertTrue(row.isHittable)
                    XCTAssertGreaterThanOrEqual(row.frame.minX, window.minX)
                    XCTAssertLessThanOrEqual(row.frame.maxX, window.maxX)
                    XCTAssertFalse((row.value as? String ?? "").isEmpty, "The current date must be available to VoiceOver.")
                }
                let start = dateRows[0]
                let initialDate = start.value as? String
                tap(start, in: app)
                let calendar = app.buttons["timeline.dateRange.calendarDone"]
                XCTAssertTrue(calendar.waitForExistence(timeout: 10), "The full-width date row must open the system calendar.")
                capture("Timeline-date-calendar-\(language)", app, stableSurface: calendar)
                let cancelCalendar = app.buttons["timeline.dateRange.calendarCancel"]
                tap(cancelCalendar, in: app)
                XCTAssertEqual(start.value as? String, initialDate)
                revealFully(from: start, through: start, in: app)
            }
            capture("Timeline-date-range-\(language)", app, stableSurface: startDate)
            tap(apply, in: app)
            XCTAssertEqual(count.label, english ? "0 moments" : "0 条记录")
            capture("Timeline-range-empty-\(language)", app, stableSurface: count)

            tap(advanced, in: app)
            tap(range, in: app)
            guard app.state == .runningForeground else {
                return XCTFail("Removing the date range must leave the filter sheet open.")
            }
            XCTAssertFalse(startDate.exists)
            tap(apply, in: app)
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")
            tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
            XCTAssertEqual(app.staticTexts["detail.note"].label, "Synthetic note for timeline filtering.")
            goBack(app)
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")
            tap(advanced, in: app)
            tap(tags, in: app)
            XCTAssertTrue(matchAll.isSelected)
            reveal(connected, in: app)
            XCTAssertTrue(connected.isSelected)
            reveal(relaxed, in: app)
            XCTAssertFalse(relaxed.isSelected)
            tap(relaxed, in: app)
            tap(tagsDone, in: app)
            tap(app.buttons["timeline.dateAndTag.cancel"], in: app)
            tap(advanced, in: app)
            tap(tags, in: app)
            reveal(connected, in: app)
            XCTAssertTrue(connected.isSelected)
            reveal(relaxed, in: app)
            XCTAssertFalse(relaxed.isSelected, "Dismissing the outer filter must roll back draft tag changes.")
            tap(tagsDone, in: app)
            tap(apply, in: app)

            tap(app.buttons["timeline.favorites"], in: app)
            chooseMomentFilter(english ? "Together" : "共同", in: app)
            let search = revealTimelineSearch(in: app)
            tap(search, in: app)
            search.typeText("Happy")
            guard submitTimelineSearch(language: language, app: app) else { return }
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")
            let resultFilters = app.buttons["timeline.search.dateAndTag"]
            guard resultFilters.waitForExistence(timeout: 5) else {
                captureFailure("Tag-filter-search-entry-missing-\(language)", app)
                return XCTFail("Submitted search must offer date and tag controls without clearing the query.")
            }
            reveal(resultFilters, in: app)
            assertToolbarTarget(resultFilters)
            capture("Tag-filter-search-entry-\(language)", app, stableSurface: resultFilters)
            tap(resultFilters, in: app)
            tap(tags, in: app)
            tap(relaxed, in: app)
            tap(tagsDone, in: app)
            tap(apply, in: app)
            XCTAssertEqual(count.label, english ? "0 moments" : "0 条记录")
            XCTAssertEqual(revealTimelineSearch(in: app).value as? String, "Happy")

            tap(resultFilters, in: app)
            tap(tags, in: app)
            tap(relaxed, in: app)
            tap(tagsDone, in: app)
            tap(app.buttons["timeline.dateAndTag.cancel"], in: app)
            XCTAssertEqual(count.label, english ? "0 moments" : "0 条记录")
            XCTAssertEqual(revealTimelineSearch(in: app).value as? String, "Happy")
            capture("Tag-filter-search-conflict-\(language)", app, stableSurface: resultFilters)

            tap(resultFilters, in: app)
            tap(tags, in: app)
            tap(relaxed, in: app)
            tap(tagsDone, in: app)
            tap(apply, in: app)
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")
            tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
            XCTAssertEqual(app.staticTexts["detail.note"].label, "Synthetic note for timeline filtering.")
            goBack(app)
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")
            XCTAssertEqual(revealTimelineSearch(in: app).value as? String, "Happy")
            tap(app.buttons["timeline.clearFilters"], in: app)
            XCTAssertEqual(count.label, english ? "2 moments" : "2 条记录")
            XCTAssertFalse(app.staticTexts["timeline.dateAndTag.summary"].exists)
            app.terminate()
        }
    }

    func testRecordAgainCopiesOnlyTypeAndTags() {
        let app = makeApp()
        app.launchEnvironment["PM_UI_TEST_READING_NOTE"] = "The original private reflection."
        app.launch()
        selectTab("Timeline", "时间线", app: app)
        let rows = app.buttons.matching(identifier: "moment.row")
        let happy = rows.matching(NSPredicate(format: "label CONTAINS %@", "Happy")).firstMatch
        let calm = rows.matching(NSPredicate(format: "label CONTAINS %@", "Calm")).firstMatch
        let again = app.buttons["detail.recordAgain"]
        let minutes = app.textFields["recap.minutes"]
        let seconds = app.textFields["recap.seconds"]

        tap(happy, in: app)
        tap(again, in: app)
        revealFully(from: minutes, through: seconds, in: app)
        XCTAssertEqual(minutes.value as? String, "0")
        XCTAssertEqual(seconds.value as? String, "0")
        let note = app.textViews["recap.note"]
        reveal(note, in: app)
        XCTAssertEqual(note.value as? String ?? "", "")
        tap(app.buttons["recap.cancel"], in: app)
        XCTAssertEqual(app.staticTexts["detail.note"].label, "The original private reflection.")
        goBack(app)

        tap(calm, in: app)
        XCTAssertFalse(again.exists)
        tap(app.buttons["detail.favorite"], in: app)
        tap(again, in: app)
        let solo = app.buttons["recap.kind.Solo"]
        let relaxed = app.buttons["recap.tag.Relaxed"]
        reveal(solo, in: app)
        XCTAssertTrue(solo.isSelected)
        reveal(relaxed, in: app)
        XCTAssertTrue(relaxed.isSelected)
        XCTAssertFalse(app.buttons["recap.tag.Connected"].isSelected)
        capture("Record-again-tag-en", app, stableSurface: relaxed)
        tap(app.buttons["recap.saveToolbar"], in: app)
        XCTAssertEqual(app.staticTexts["detail.kind"].label, "Solo")
        XCTAssertEqual(app.buttons["detail.favorite"].label, "Remove from favorites")
        goBack(app)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "3 moments")
    }

    func testJournalReadingSample() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            let noteText = english
                ? "We came home in the evening, turned the lights down and sat by the window with tea. I meant to catch up on messages, but put my phone aside when I heard the rain.\n\nWe talked about the day and let the room go quiet again. The tea cooled in our cups. I want to remember the light on the windowsill and how unhurried we felt."
                : "傍晚回到家，我们把灯调暗了一点，坐在窗边喝茶。雨声还在，屋里很安静。我本来想趁这段空闲回消息，后来只是把手机放在一旁。\n\n聊到白天的事时，谁也没有赶着解释。茶渐渐凉了，我记得窗台上的光，也记得这一小段时间有多从容。"
            app.launchEnvironment["PM_UI_TEST_READING_NOTE"] = noteText
            app.launch()
            let start = app.buttons["today.startMoment"]
            XCTAssertTrue(start.waitForExistence(timeout: 15))
            capture("Reading-sample-home-\(language)", app, stableSurface: start)
            selectTab("Timeline", "时间线", language: language, app: app)
            let favorites = app.buttons["timeline.favorites"]
            tap(favorites, in: app)
            let count = app.staticTexts["timeline.resultCount"]
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")

            let timeline = app.scrollViews.firstMatch
            let search = app.searchFields.firstMatch
            if !search.isHittable { timeline.swipeDown() }
            let firstRecord = app.buttons.matching(identifier: "moment.row").firstMatch
            XCTAssertTrue(firstRecord.waitForExistence(timeout: 5))
            XCTAssertTrue(firstRecord.isHittable, "The first record should be reachable from the top of the timeline.")
            let window = app.windows.firstMatch.frame
            let tabBar = app.tabBars.firstMatch
            let contentBottom = tabBar.exists && tabBar.frame.minY > window.midY ? tabBar.frame.minY : window.maxY
            let recordFrame = firstRecord.frame
            let visibleTarget = min(contentBottom, recordFrame.maxY) - recordFrame.minY
            XCTAssertGreaterThanOrEqual(visibleTarget, 44, "Show a usable 44-point area of the first record above the tab bar.")
            capture("Reading-sample-timeline-\(language)", app)
            guard visibleTarget >= 44 else { return }
            firstRecord.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 22 / recordFrame.height)).tap()

            let favorite = app.buttons["detail.favorite"]
            XCTAssertEqual(favorite.label, english ? "Remove from favorites" : "取消收藏")
            assertToolbarTarget(favorite)
            capture("Reading-sample-detail-\(language)", app, stableSurface: favorite)
            let note = app.staticTexts["detail.note"]
            let kind = app.staticTexts["detail.kind"]
            XCTAssertTrue(kind.exists)
            XCTAssertLessThan(note.frame.minY, kind.frame.minY, "The note should precede secondary reflection details.")
            reveal(note, in: app)
            XCTAssertTrue(note.label.hasPrefix(english ? "We came home" : "傍晚回到家"))
            XCTAssertTrue(note.label.contains(english ? "The tea cooled" : "茶渐渐凉了"))
            capture("Reading-sample-note-\(language)", app, stableSurface: note)
            goBack(app)
            XCTAssertEqual(count.label, english ? "1 moment" : "1 条记录")
            tap(app.buttons["timeline.clearFilters"], in: app)
            XCTAssertEqual(count.label, english ? "2 moments" : "2 条记录")
            tap(app.buttons["timeline.dateAndTag"], in: app)
            let filterHeading = app.navigationBars[english ? "Filters" : "筛选"]
            let regularHeading = app.navigationBars[english ? "Dates and tags" : "日期和标签"]
            let sheet = app.buttons["timeline.dateAndTag.apply"]
            XCTAssertTrue(sheet.waitForExistence(timeout: 5))
            XCTAssertTrue(filterHeading.exists || regularHeading.exists)
            capture("Reading-sample-filters-\(language)", app, stableSurface: sheet)
            app.terminate()
        }
    }

    func testQuickRecordCanBeCompletedLaterAndReusesCustomTags() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launch()
            let quick = app.buttons["today.quickRecord"]
            let save = app.buttons["recap.saveToolbar"]
            let edit = app.buttons["detail.editToolbar"]
            let openingField = app.staticTexts["recap.quickDefaults"]

            tap(quick, in: app)
            XCTAssertTrue(openingField.waitForExistence(timeout: 6))
            XCTAssertTrue(save.isHittable)
            XCTAssertFalse(app.textFields["recap.minutes"].exists)
            capture("Quick-record-\(language)", app, stableSurface: save)
            tap(app.buttons["recap.cancel"], in: app)
            selectTab("Timeline", "时间线", language: language, app: app)
            let count = app.staticTexts["timeline.resultCount"]
            XCTAssertEqual(count.label, english ? "0 moments" : "0 条记录")

            selectTab("Today", "今天", language: language, app: app)
            tap(quick, in: app)
            tap(save, in: app)
            XCTAssertTrue(edit.waitForExistence(timeout: 8))
            tap(edit, in: app)
            let tagInput = tagEditorField(in: app)
            tap(app.buttons["recap.customTags"], in: app)
            tap(tagInput, in: app)
            tagInput.typeText("Weekend")
            let addTag = app.buttons["recap.addTagKeyboard"].firstMatch
            let keyboard = app.keyboards.firstMatch
            XCTAssertTrue(addTag.waitForExistence(timeout: 10))
            XCTAssertTrue(keyboard.exists)
            assertToolbarTarget(addTag)
            XCTAssertLessThanOrEqual(addTag.frame.maxY, keyboard.frame.minY,
                "Adding a tag must remain available above the software keys while typing.")
            XCTAssertTrue(addTag.isHittable)
            capture("Quick-record-tag-typing-\(language)", app, stableSurface: addTag)
            addTag.tap()
            let selectedTag = app.buttons["recap.tag.Weekend"]
            XCTAssertTrue(selectedTag.waitForExistence(timeout: 5))
            XCTAssertTrue(selectedTag.isSelected)
            capture("Quick-record-tag-\(language)", app)
            tap(save, in: app)
            XCTAssertTrue(edit.waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts["Weekend"].exists)
            goBack(app)

            tap(quick, in: app)
            tap(app.buttons["recap.quickDetails"], in: app)
            tap(app.buttons["recap.customTags"], in: app)
            tap(tagInput, in: app)
            tagInput.typeText("weekend\n")
            XCTAssertTrue(selectedTag.isSelected)
            XCTAssertFalse(app.buttons["recap.tag.weekend"].exists)
            app.terminate()
            app.launch()
            tap(app.buttons["today.resumeDraft"], in: app)
            XCTAssertTrue(selectedTag.waitForExistence(timeout: 5))
            XCTAssertTrue(selectedTag.isSelected)
            tap(save, in: app)
            selectTab("Timeline", "时间线", language: language, app: app)
            XCTAssertEqual(count.label, english ? "2 moments" : "2 条记录")
            app.terminate()
        }
    }

    func testOversizedCustomTagCanBeCorrectedWithoutLeavingTheKeyboard() {
        let valid = "Quiet tea by the open window with a slow song and a blue journal"
        let oversized = valid + "s"
        XCTAssertEqual(valid.count, 64)

        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launch()
            let save = app.buttons["recap.saveToolbar"]
            let detailAddTags = app.buttons["detail.addTags"]
            tap(app.buttons["today.quickRecord"], in: app)
            tap(save, in: app)
            tap(detailAddTags, in: app)

            let unsavedTag = app.buttons["recap.tag.Relaxed"]
            tap(unsavedTag, in: app)
            XCTAssertTrue(unsavedTag.isSelected)
            tap(app.buttons["recap.cancel"], in: app)
            tap(app.buttons[english ? "Discard" : "放弃"], in: app)
            XCTAssertTrue(detailAddTags.waitForExistence(timeout: 10))
            capture("Month-calendar-tag-limit-\(language)-discarded", app, stableSurface: detailAddTags)
            tap(detailAddTags, in: app)
            XCTAssertTrue(unsavedTag.waitForExistence(timeout: 5))
            XCTAssertFalse(unsavedTag.isSelected)

            let field = tagEditorField(in: app)
            let keyboard = app.keyboards.firstMatch
            let add = app.buttons["recap.addTagKeyboard"].firstMatch
            tap(field, in: app)
            XCTAssertTrue(keyboard.waitForExistence(timeout: 10) && keyboard.isHittable)
            field.typeText(oversized)
            XCTAssertEqual(field.value as? String, oversized)
            XCTAssertTrue(add.waitForExistence(timeout: 10) && add.isHittable)
            add.tap()

            let error = app.staticTexts["recap.tagError"]
            let warning = english ? "Each tag must contain 1 to 64 characters." : "每个标签需包含 1 到 64 个字符。"
            if !keyboard.isHittable || !add.isHittable {
                captureFailure("Month-calendar-tag-limit-\(language)-keyboard-dismissed", app)
                XCTFail("Rejecting an oversized tag must keep both the keyboard and its Add action available.")
            }
            XCTAssertEqual(field.value as? String, oversized)
            XCTAssertFalse(app.buttons["recap.tag.\(oversized)"].exists)
            let count = app.staticTexts["recap.tagCount"]
            XCTAssertTrue(count.waitForExistence(timeout: 5) && count.isHittable)
            XCTAssertEqual(count.label, english ? "Tag, 65 of 64 characters" : "标签，65 个字符，上限 64")
            XCTAssertEqual(count.value as? String, warning)
            if error.exists { XCTAssertEqual(error.label, warning) }
            capture("Month-calendar-tag-limit-\(language)-oversized", app, stableSurface: add)

            field.typeText(XCUIKeyboardKey.delete.rawValue)
            XCTAssertEqual(field.value as? String, valid)
            XCTAssertFalse(error.exists)
            XCTAssertTrue(count.isHittable)
            XCTAssertEqual(count.label, english ? "Tag, 64 of 64 characters" : "标签，64 个字符，上限 64")
            XCTAssertTrue((count.value as? String ?? "").isEmpty)
            capture("Month-calendar-tag-limit-\(language)-corrected", app, stableSurface: add)
            add.tap()
            XCTAssertTrue(app.buttons["recap.tag.\(valid)"].isSelected)
            tap(save, in: app)
            let saved = app.staticTexts[valid].firstMatch
            XCTAssertTrue(saved.waitForExistence(timeout: 10))
            reveal(saved, in: app)
            XCTAssertEqual(saved.label, valid)
            capture("Month-calendar-tag-limit-\(language)-saved", app, stableSurface: saved)
            app.terminate()
        }
    }

    func testReviewTabBrowsesPeriodsAndOpensFilteredRecord() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launch()
            XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 15))
            let tab = app.buttons.matching(NSPredicate(format: "label == %@", english ? "Review" : "回顾")).firstMatch
            guard tab.waitForExistence(timeout: 5) else {
                captureFailure("Review-tab-unavailable-\(language)", app)
                return XCTFail("Review must have its own native tab.")
            }
            tab.tap()

            let count = app.staticTexts["weekReview.count"]
            let range = app.staticTexts["weekReview.range"]
            let empty = app.staticTexts["weekReview.empty"]
            let month = app.buttons["review.month"]
            let week = app.buttons["review.week"]
            let previous = app.buttons["review.previous"]
            let next = app.buttons["review.next"]
            let zero = english ? "0 moments" : "0 条记录"
            let two = english ? "2 moments" : "2 条记录"

            XCTAssertTrue(count.waitForExistence(timeout: 10))
            XCTAssertEqual(count.label, zero)
            XCTAssertEqual(week.label, english ? "Week" : "周")
            XCTAssertEqual(month.label, english ? "Month" : "月")
            XCTAssertTrue(week.isSelected)
            XCTAssertFalse(next.isEnabled)
            XCTAssertEqual(empty.label, english ? "No moments in this period" : "这段时间还没有记录")
            capture("Review-tab-empty-\(language)", app, stableSurface: range)

            selectTab("Today", "今天", language: language, app: app)
            tap(app.buttons["today.addRecord"], in: app)
            tap(app.buttons["recap.saveToolbar"], in: app)
            XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
            tap(app.buttons["today.addRecord"], in: app)
            let happyChoice = app.buttons["recap.mood.Happy"]
            revealFully(from: happyChoice, through: happyChoice, in: app)
            happyChoice.tap()
            XCTAssertTrue(happyChoice.isSelected)
            tap(app.buttons["recap.saveToolbar"], in: app)
            XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
            tab.tap()

            XCTAssertTrue(count.waitForExistence(timeout: 10))
            XCTAssertEqual(count.label, two)
            let currentWeek = range.label
            tap(previous, in: app)
            XCTAssertNotEqual(range.label, currentWeek)
            XCTAssertEqual(count.label, zero)
            XCTAssertTrue(empty.exists)
            tap(next, in: app)
            XCTAssertEqual(range.label, currentWeek)
            XCTAssertEqual(count.label, two)

            tap(month, in: app)
            XCTAssertTrue(month.isSelected)
            XCTAssertEqual(count.label, two)
            let currentMonth = range.label
            XCTAssertNotEqual(currentMonth, currentWeek)
            capture("Review-tab-month-\(language)", app, stableSurface: range)
            tap(previous, in: app)
            XCTAssertNotEqual(range.label, currentMonth)
            XCTAssertEqual(count.label, zero)
            tap(app.buttons["review.jumpDate"], in: app)
            tap(app.buttons["review.selectToday"], in: app)
            tap(app.buttons["review.applyDate"], in: app)
            XCTAssertTrue(range.waitForExistence(timeout: 10))
            XCTAssertEqual(range.label, currentMonth)
            XCTAssertEqual(count.label, two)

            let happy = app.buttons["weekReview.mood.Happy"]
            revealFully(from: happy, through: happy, in: app)
            XCTAssertGreaterThanOrEqual(happy.frame.height, 44)
            assertAboveBottomTabBar(happy, message: "Mood filter must clear the tab bar.", app: app)
            happy.tap()
            XCTAssertTrue(happy.isSelected)
            let records = app.buttons.matching(identifier: "weekReview.moment")
            XCTAssertEqual(records.count, 1)
            let record = records.firstMatch
            revealFully(from: record, through: record, in: app)
            XCTAssertTrue(app.staticTexts.matching(identifier: "review.recordDay").firstMatch.exists)
            capture("Review-tab-filtered-\(language)", app, stableSurface: record)
            record.tap()
            XCTAssertTrue(app.buttons["detail.edit"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts[english ? "Happy" : "愉悦"].exists)
            goBack(app)
            XCTAssertTrue(range.waitForExistence(timeout: 10))
            XCTAssertEqual(range.label, currentMonth)
            XCTAssertTrue(happy.isSelected)
            tap(app.buttons["review.clearMood"], in: app)
            XCTAssertEqual(records.count, 2)
            app.terminate()
        }
    }

    func testWeekReviewShowsLocalRecords() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launch()
            XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 15))

            let weekMenu = app.buttons["today.weekMenu"]
            let weekContext = weekMenu.exists ? weekMenu : app.staticTexts[english ? "This week" : "本周"]
            reveal(weekContext, in: app)
            capture("Today-week-context-\(language)", app, stableSurface: weekContext)
            let entry = app.buttons["today.weekReview"]
            guard entry.waitForExistence(timeout: 5) else {
                captureFailure("Week-review-entry-unavailable-\(language)", app)
                return XCTFail("Today must provide a native Week in review entry.")
            }
            XCTAssertEqual(entry.label, english ? "Week in review" : "本周回顾")
            revealFully(from: entry, through: entry, in: app)
            waitForStableFrame(entry, requireHittable: true, message: "The full review entry must settle before tapping.")
            XCTAssertGreaterThanOrEqual(entry.frame.height, 44)
            assertAboveBottomTabBar(entry, message: "Review entry must clear the tab bar.", app: app)
            capture("Week-review-entry-\(language)", app, stableSurface: entry)
            entry.tap()

            let count = app.staticTexts["weekReview.count"]
            let range = app.staticTexts["weekReview.range"]
            let empty = app.staticTexts["weekReview.empty"]
            let records = app.buttons.matching(identifier: "weekReview.moment")
            XCTAssertTrue(count.waitForExistence(timeout: 10))
            XCTAssertEqual(count.label, english ? "0 moments" : "0 条记录")
            XCTAssertTrue(range.exists)
            XCTAssertFalse(range.label.isEmpty)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(range.frame))
            XCTAssertEqual(empty.label, english ? "No moments this week" : "本周还没有记录")
            XCTAssertEqual(records.count, 0)
            capture("Week-review-empty-\(language)", app, stableSurface: count)
            goBack(app)

            tap(app.buttons["today.addRecord"], in: app)
            tap(app.buttons["recap.saveToolbar"], in: app)
            XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
            tap(entry, in: app)
            XCTAssertTrue(count.waitForExistence(timeout: 10))
            let one = english ? "1 moment" : "1 条记录"
            XCTAssertEqual(count.label, one)
            XCTAssertFalse(empty.exists)
            let mood = app.descendants(matching: .any).matching(identifier: "weekReview.mood.Calm").firstMatch
            XCTAssertTrue(mood.waitForExistence(timeout: 10))
            XCTAssertEqual(mood.label, english ? "Calm" : "平静")
            XCTAssertEqual(mood.value as? String, one)
            XCTAssertEqual(records.count, 1)
            let record = records.firstMatch
            XCTAssertEqual(record.frame.minX, range.frame.minX, accuracy: 1)
            XCTAssertGreaterThanOrEqual(app.windows.firstMatch.frame.intersection(record.frame).height, 44,
                "A one-record review must show at least one touch target on its first screen.")
            capture("Week-review-single-\(language)", app, stableSurface: count)

            revealFully(from: record, through: record, in: app)
            XCTAssertGreaterThanOrEqual(record.frame.height, 44)
            capture("Week-review-record-\(language)", app, stableSurface: record)
            record.tap()
            XCTAssertTrue(app.buttons["detail.edit"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.navigationBars[english ? "Moment details" : "记录详情"].exists)
            XCTAssertTrue(app.staticTexts[english ? "Calm" : "平静"].exists)
            goBack(app)
            XCTAssertTrue(count.waitForExistence(timeout: 10))
            XCTAssertEqual(count.label, one)
            app.terminate()
        }
    }

    func testMonthHighlightsOpenFavoritesAndMatchingFeelings() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launchArguments.append("-pm-ui-test-review-comparison-fixture")
            app.launch()
            selectTab("Review", "回顾", language: language, app: app)
            tap(app.buttons["review.month"], in: app)
            let favorite = app.buttons["review.highlights.favorites"]
            XCTAssertFalse(favorite.exists, "A month without a favorite must not invent a highlight.")
            tap(app.buttons["review.previous"], in: app)
            let date = app.staticTexts["weekReview.range"].label
            reveal(favorite, in: app)
            XCTAssertEqual(favorite.value as? String, english ? "1 moment" : "1 条记录")
            capture("Month-highlights-\(language)", app, stableSurface: favorite)
            tap(favorite, in: app)
            let records = app.buttons.matching(identifier: "weekReview.moment")
            tap(records.firstMatch, in: app)
            XCTAssertEqual(app.staticTexts["detail.note"].label, "previous-month-first-entry")
            goBack(app)
            XCTAssertEqual(app.staticTexts["weekReview.range"].label, date)
            XCTAssertTrue(app.buttons["review.clearMood"].exists)
            XCTAssertEqual(records.count, 1)

            let calm = app.buttons["review.highlights.mood.Calm"]
            reveal(calm, in: app)
            XCTAssertEqual(calm.value as? String, english ? "2 moments" : "2 条记录")
            tap(calm, in: app)
            tap(records.firstMatch, in: app)
            XCTAssertEqual(app.staticTexts["detail.note"].label, "previous-month-second-entry")
            app.terminate()
        }
    }

    func testReviewComparisonOpensRecordsFromPreviousMonth() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launchArguments.append("-pm-ui-test-review-comparison-fixture")
            app.launch()
            selectTab("Review", "回顾", language: language, app: app)
            tap(app.buttons["review.month"], in: app)
            let range = app.staticTexts["weekReview.range"]
            let selectedRange = range.label
            let compare = app.buttons["review.compare"]
            XCTAssertEqual(compare.label, english ? "Compare with previous period" : "与上一周期对照")
            revealFully(from: compare, through: compare, in: app)
            waitForStableFrame(compare, requireHittable: true, message: "The comparison action must be ready to open.")
            assertToolbarTarget(compare)
            assertAboveBottomTabBar(compare, message: "The full comparison action must clear the tab bar.", app: app)
            compare.tap()
            let selected = app.buttons["review.selected.records"]
            let previous = app.buttons["review.previous.records"]
            guard selected.waitForExistence(timeout: 10) else {
                captureFailure("Review-comparison-did-not-expand-\(language)", app)
                return XCTFail("One tap on the visible comparison action must expand the periods.")
            }
            XCTAssertEqual(selected.label, english ? "1 moment" : "1 条记录")
            XCTAssertEqual(previous.label, english ? "2 moments" : "2 条记录")
            XCTAssertEqual(previous.value as? String, english ? "1 day with entries" : "1 天有记录")
            XCTAssertFalse(app.buttons["review.comparisonMood.selected.Connected"].exists)
            let mood = app.buttons["review.comparisonMood.previous.Calm"]
            revealFully(from: mood, through: mood, in: app)
            assertToolbarTarget(mood)
            assertAboveBottomTabBar(mood, message: "The previous period action must clear the tab bar.", app: app)
            capture("Review-comparison-\(language)", app, stableSurface: mood)
            mood.tap()
            XCTAssertNotEqual(range.label, selectedRange)
            let records = app.buttons.matching(identifier: "weekReview.moment")
            XCTAssertEqual(records.count, 2)
            tap(records.firstMatch, in: app)
            let note = app.staticTexts["detail.note"]
            reveal(note, in: app)
            XCTAssertEqual(note.label, "previous-month-second-entry")
            goBack(app)
            XCTAssertTrue(app.buttons["weekReview.mood.Calm"].isSelected)
            XCTAssertFalse(compare.exists)
            app.terminate()
        }
    }

    func testQuickJournalJourney() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launch()
            let quick = app.buttons["today.quickRecord"]
            let save = app.buttons["recap.saveToolbar"]
            let edit = app.buttons["detail.editToolbar"]
            let addedTag = app.staticTexts["Weekend"]
            let one = english ? "1 moment" : "1 条记录"
            let today = Calendar.current.component(.day, from: .now)

            XCTAssertTrue(quick.waitForExistence(timeout: 10))
            XCTAssertTrue(quick.isHittable)
            XCTAssertEqual(quick.label, english ? "Quick record" : "快捷记录")
            assertToolbarTarget(quick)
            let manual = app.buttons["today.addRecord"]
            XCTAssertGreaterThan(quick.frame.minY, app.buttons["today.startMoment"].frame.minY)
            XCTAssertGreaterThanOrEqual(manual.frame.minY, quick.frame.minY)
            capture("Journal-journey-01-home-\(language)", app, stableSurface: quick)
            quick.tap()
            capture("Journal-journey-02-quick-\(language)", app, stableSurface: save)
            tap(save, in: app)
            XCTAssertTrue(edit.waitForExistence(timeout: 10))
            let addTags = app.buttons["detail.addTags"]
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "detail.quickSaved").firstMatch.exists)
            XCTAssertTrue(addTags.waitForExistence(timeout: 5) && addTags.isHittable)
            assertToolbarTarget(addTags)
            capture("Journal-journey-03-saved-\(language)", app, stableSurface: addTags)

            addTags.tap()
            let field = tagEditorField(in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 8))
            XCTAssertFalse(app.textFields["recap.minutes"].exists)
            tap(field, in: app)
            field.typeText("Weekend")
            let addTag = app.buttons["recap.addTagKeyboard"].firstMatch
            capture("Journal-journey-04-tag-\(language)", app, stableSurface: addTag)
            tap(addTag, in: app)
            XCTAssertTrue(app.buttons["recap.tag.Weekend"].isSelected)
            tap(save, in: app)
            XCTAssertTrue(addedTag.waitForExistence(timeout: 10))
            goBack(app)

            selectTab("Timeline", "时间线", language: language, app: app)
            let search = revealTimelineSearch(in: app)
            tap(search, in: app)
            search.typeText("Weekend")
            guard submitTimelineSearch(language: language, app: app) else { return }
            let result = app.buttons.matching(identifier: "moment.row").firstMatch
            XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, one)
            XCTAssertTrue(result.label.contains("Weekend"))
            capture("Journal-journey-05-found-\(language)", app, stableSurface: result)
            tap(result, in: app)
            XCTAssertTrue(addedTag.waitForExistence(timeout: 10))
            goBack(app)
            XCTAssertEqual(app.searchFields.firstMatch.value as? String, "Weekend")

            selectTab("Review", "回顾", language: language, app: app)
            tap(app.buttons["review.month"], in: app)
            let choose = app.buttons["review.calendar.chooseDay"]
            if choose.exists { tap(choose, in: app) }
            let day = app.buttons["review.calendar.day.\(today)"]
            reveal(day, in: app)
            XCTAssertEqual(day.value as? String, one)
            capture("Journal-journey-06-calendar-\(language)", app, stableSurface: day)
            tap(day, in: app)
            let record = app.buttons.matching(identifier: "weekReview.moment").firstMatch
            reveal(record, in: app)
            XCTAssertFalse(app.staticTexts[english ? "Feelings" : "感受分布"].exists)
            capture("Journal-journey-07-day-\(language)", app, stableSurface: record)
            tap(record, in: app)
            XCTAssertTrue(addedTag.waitForExistence(timeout: 10))
            goBack(app)
            XCTAssertTrue(app.buttons["review.clearMood"].exists)
            XCTAssertTrue(record.exists)
            app.terminate()
        }
    }

    func testMonthCalendarOpensTheDayAndUpdatesAfterDeletion() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            app.launchArguments.append("-pm-ui-test-review-comparison-fixture")
            app.launch()
            selectTab("Review", "回顾", language: language, app: app)
            tap(app.buttons["review.month"], in: app)
            tap(app.buttons["review.previous"], in: app)
            let range = app.staticTexts["weekReview.range"]
            let previousMonth = range.label
            let chooseDay = app.buttons["review.calendar.chooseDay"]
            let dayOne = app.buttons["review.calendar.day.1"]
            let dayTwo = app.buttons["review.calendar.day.2"]
            let toggleDays = app.buttons["review.calendar.toggleDays"]
            func switchDays(showingAll: Bool) {
                let expected = showingAll
                    ? (english ? "Show recorded days" : "只看有记录的日期")
                    : (english ? "Show all days" : "显示全部日期")
                tap(toggleDays, in: app)
                let switched = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    toggleDays.exists && toggleDays.label == expected
                }, object: nil)
                if XCTWaiter.wait(for: [switched], timeout: 5) != .completed {
                    captureFailure("Month-calendar-toggle-did-not-change-\(language)", app)
                    XCTFail("One tap must switch the date list and reveal the other action.")
                }
            }
            let usesDayList = chooseDay.exists
            if usesDayList {
                tap(chooseDay, in: app)
                guard toggleDays.waitForExistence(timeout: 5) else {
                    captureFailure("Month-calendar-recorded-days-missing-\(language)", app)
                    return XCTFail("The accessible calendar must offer a recorded-days list with access to all dates.")
                }
                XCTAssertEqual(toggleDays.label, english ? "Show all days" : "显示全部日期")
                XCTAssertFalse(dayTwo.exists, "An empty date must not occupy space in the recorded-days list.")
                assertToolbarTarget(toggleDays)
            }
            reveal(dayOne, in: app)
            XCTAssertEqual(dayOne.value as? String, english ? "2 moments" : "2 条记录")
            assertToolbarTarget(dayOne)
            capture("Month-calendar-\(language)", app, stableSurface: dayOne)
            tap(dayOne, in: app)

            let records = app.buttons.matching(identifier: "weekReview.moment")
            let clear = app.buttons["review.clearMood"]
            XCTAssertTrue(clear.waitForExistence(timeout: 8))
            XCTAssertEqual(records.count, 2)
            tap(records.firstMatch, in: app)
            XCTAssertEqual(app.staticTexts["detail.note"].label, "previous-month-second-entry")
            goBack(app)
            XCTAssertTrue(clear.exists)
            XCTAssertEqual(range.label, previousMonth)

            tap(records.firstMatch, in: app)
            tap(app.buttons["detail.delete"], in: app)
            let delete = app.buttons[english ? "Delete moment" : "删除记录"]
            tap(delete, in: app)
            XCTAssertTrue(clear.waitForExistence(timeout: 8))
            XCTAssertEqual(records.count, 1)
            tap(clear, in: app)
            if usesDayList {
                tap(chooseDay, in: app)
                XCTAssertFalse(dayTwo.exists)
                switchDays(showingAll: true)
                reveal(dayTwo, in: app)
                capture("Month-calendar-all-dates-\(language)", app, stableSurface: dayTwo)
                switchDays(showingAll: false)
                XCTAssertFalse(dayTwo.exists)
                switchDays(showingAll: true)
            }
            XCTAssertEqual(dayOne.value as? String, english ? "1 moment" : "1 条记录")
            tap(dayTwo, in: app)
            let empty = app.staticTexts["review.calendar.emptyDay"]
            XCTAssertTrue(empty.waitForExistence(timeout: 8))
            XCTAssertEqual(empty.label, english ? "No moments on this day" : "这一天还没有记录")
            XCTAssertEqual(records.count, 0)
            capture("Month-calendar-empty-day-\(language)", app, stableSurface: empty)
            if usesDayList {
                tap(chooseDay, in: app)
                reveal(dayTwo, in: app)
                XCTAssertTrue(dayTwo.isSelected, "Reopening from a selected empty date must show its selection.")
                tap(dayTwo, in: app)
            }
            let add = app.buttons["review.calendar.addMoment"]
            guard add.waitForExistence(timeout: 5) else {
                captureFailure("Month-calendar-add-missing-\(language)", app)
                return XCTFail("An empty historical calendar day must offer a way to add a moment.")
            }
            XCTAssertEqual(add.label, english ? "Add for this day" : "补记这一天")
            revealFully(from: add, through: add, in: app)
            assertToolbarTarget(add)
            capture("Month-calendar-add-empty-\(language)", app, stableSurface: add)
            tap(add, in: app)
            let save = app.buttons["recap.saveToolbar"]
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            capture("Month-calendar-add-form-\(language)", app, stableSurface: save)
            tap(app.buttons["recap.cancel"], in: app)
            XCTAssertTrue(empty.waitForExistence(timeout: 8))
            XCTAssertEqual(records.count, 0, "Cancel must leave the selected day empty.")
            XCTAssertEqual(range.label, previousMonth)

            tap(add, in: app)
            tap(app.buttons["recap.mood.Happy"], in: app)
            tap(save, in: app)
            XCTAssertTrue(add.waitForExistence(timeout: 8))
            XCTAssertEqual(range.label, previousMonth)
            XCTAssertFalse(empty.exists)
            XCTAssertEqual(records.count, 1, "Save must return to the day that received the moment.")
            capture("Month-calendar-added-day-\(language)", app, stableSurface: add)
            tap(clear, in: app)
            if usesDayList { tap(chooseDay, in: app) }
            reveal(dayTwo, in: app)
            XCTAssertEqual(dayTwo.value as? String, english ? "1 moment" : "1 条记录")
            XCTAssertEqual(dayOne.value as? String, english ? "1 moment" : "1 条记录")
            tap(dayTwo, in: app)
            tap(add, in: app)
            let draftMood = app.buttons["recap.mood.Happy"]
            tap(draftMood, in: app)
            XCTAssertTrue(draftMood.isSelected)
            app.terminate()
            app.launch()

            selectTab("Review", "回顾", language: language, app: app)
            tap(app.buttons["review.month"], in: app)
            tap(app.buttons["review.previous"], in: app)
            if usesDayList { tap(chooseDay, in: app) }
            tap(dayTwo, in: app)
            tap(add, in: app)
            let conflict = app.alerts[english ? "Unfinished draft" : "未完成的草稿"]
            XCTAssertTrue(conflict.waitForExistence(timeout: 8))
            let cancelConflict = conflict.buttons[english ? "Cancel" : "取消"]
            waitForStableFrame(cancelConflict, requireHittable: true, message: "Cancel must be visible in the draft alert.")
            XCTAssertTrue(conflict.frame.contains(cancelConflict.frame), "The alert must show the complete cancel action.")
            capture("Month-calendar-draft-conflict-\(language)", app, stableSurface: cancelConflict)
            cancelConflict.tap()
            XCTAssertTrue(conflict.waitForNonExistence(timeout: 8))
            XCTAssertFalse(save.exists)
            XCTAssertEqual(records.count, 1, "Blocking a new form must preserve the day and saved records.")
            tap(clear, in: app)
            tap(app.buttons["review.previous"], in: app)
            XCTAssertNotEqual(range.label, previousMonth)
            XCTAssertTrue(app.staticTexts["weekReview.empty"].exists)
            if usesDayList {
                tap(chooseDay, in: app)
                let noRecordedDays = app.staticTexts["review.calendar.noRecordedDays"]
                XCTAssertTrue(noRecordedDays.waitForExistence(timeout: 5))
                XCTAssertFalse(dayOne.exists)
                capture("Month-calendar-no-recorded-dates-\(language)", app, stableSurface: noRecordedDays)
                switchDays(showingAll: true)
                reveal(dayOne, in: app)
                XCTAssertEqual(dayOne.value as? String, english ? "0 moments" : "0 条记录")
                tap(dayOne, in: app)
                XCTAssertTrue(empty.waitForExistence(timeout: 8))
            }
            selectTab("Today", "今天", language: language, app: app)
            tap(app.buttons["today.resumeDraft"], in: app)
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            reveal(draftMood, in: app)
            XCTAssertTrue(draftMood.isSelected, "The existing calendar draft must keep its changes.")
            app.terminate()
        }
    }

    func testCalendarEntryReturnsToMonthTags() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let one = english ? "1 moment" : "1 条记录"
            let app = makeApp(language: language)
            let tag = "Quiet morning reflections with warm tea and an open window"
            let note = "A quiet entry"
            let screenshots = "Month-calendar-journey-\(language)"
            app.launch()
            selectTab("Review", "回顾", language: language, app: app)
            tap(app.buttons["review.month"], in: app)
            tap(app.buttons["review.previous"], in: app)
            let range = app.staticTexts["weekReview.range"]
            let month = range.label
            let choose = app.buttons["review.calendar.chooseDay"]
            if choose.exists {
                tap(choose, in: app)
                tap(app.buttons["review.calendar.toggleDays"], in: app)
            }
            let day = app.buttons["review.calendar.day.2"]
            reveal(day, in: app)
            XCTAssertEqual(day.value as? String, english ? "0 moments" : "0 条记录")
            tap(day, in: app)

            let title = app.staticTexts["review.records.title"]
            let add = app.buttons["review.calendar.addMoment"]
            let clear = app.buttons["review.clearMood"]
            XCTAssertTrue(add.waitForExistence(timeout: 8))
            let date = title.label
            XCTAssertNotEqual(date, english ? "Moments" : "记录")
            revealFully(from: add, through: add, in: app)
            assertAboveBottomTabBar(add, message: "The selected day must offer an unobstructed add action.", app: app)
            capture("\(screenshots)-01-day", app, stableSurface: add)
            tap(add, in: app)
            let save = app.buttons["recap.saveToolbar"]
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            XCTAssertFalse(app.buttons["recap.yesterday"].exists, "A preselected calendar date must keep its context.")
            capture("\(screenshots)-02-form", app, stableSurface: save)
            enterCalendarTag(tag, screenshot: "\(screenshots)-03-keyboard", app: app)
            enterCalendarNote(note, language: language, screenshot: "\(screenshots)-note-keyboard", app: app)
            tap(save, in: app)

            XCTAssertTrue(add.waitForExistence(timeout: 8))
            XCTAssertEqual(title.label, date)
            XCTAssertEqual(range.label, month)
            let records = app.buttons.matching(identifier: "weekReview.moment")
            XCTAssertEqual(records.count, 1)
            tap(clear, in: app)
            let tagButton = app.buttons["review.tag.\(tag.lowercased())"]
            revealFully(from: tagButton, through: tagButton, in: app, settleDrag: true)
            XCTAssertEqual(tagButton.value as? String, one)
            capture("\(screenshots)-04-tags", app, stableSurface: tagButton)
            tap(tagButton, in: app)
            XCTAssertEqual(title.label, tag)
            XCTAssertEqual(records.count, 1)
            XCTAssertFalse(app.staticTexts[english ? "Feelings" : "感受分布"].exists)
            reveal(records.firstMatch, in: app)
            capture("\(screenshots)-05-results", app, stableSurface: records.firstMatch)
            tap(records.firstMatch, in: app)
            let tagText = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", tag)).firstMatch
            reveal(tagText, in: app)
            capture("\(screenshots)-06-detail", app, stableSurface: tagText)
            let savedNote = app.staticTexts["detail.note"]
            reveal(savedNote, in: app)
            XCTAssertEqual(savedNote.label, note)
            goBack(app)
            XCTAssertTrue(clear.waitForExistence(timeout: 8))
            XCTAssertEqual(title.label, tag)
            XCTAssertEqual(range.label, month)
            app.terminate()
        }
    }

    func testHomeDateBackfillCanBeFoundInTimeline() throws {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let locale = Locale(identifier: english ? "en_US" : "zh_CN")
            let app = makeApp(language: language)
            app.launch()
            defer { app.terminate() }
            let usesAccessibilityLayout = app.buttons["today.weekMenu"].exists

            let screenshots = "Today-\(language)-History"
            let choose = app.buttons["today.chooseDate"]
            let showDay = app.buttons["today.applyDate"]
            let title = app.staticTexts["today.dateFilterTitle"]
            let add = app.buttons["today.addSelectedDate"]
            let save = app.buttons["recap.saveToolbar"]

            func assertSelectedDayRevealed() -> Bool {
                let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    title.exists && title.isHittable && add.exists && add.isHittable
                }, object: nil)
                if XCTWaiter.wait(for: [ready], timeout: 8) != .completed {
                    captureFailure("\(screenshots)-action-missing", app)
                    XCTFail("After choosing a date, its heading and Add action must be reachable without scrolling.")
                    return false
                }
                XCTAssertGreaterThanOrEqual(title.frame.minY, app.navigationBars.firstMatch.frame.maxY - 2)
                assertAboveBottomTabBar(add, message: "The dated Add action must be fully above the bottom tabs.", app: app)
                return true
            }

            tap(choose, in: app)
            tap(app.buttons["today.selectToday"], in: app)
            tap(showDay, in: app)
            guard assertSelectedDayRevealed() else { return }
            let todayTitle = title.label
            tap(add, in: app)
            tap(save, in: app)
            XCTAssertTrue(choose.waitForExistence(timeout: 8))

            let yesterday = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: .now))
            let shortDate = Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale).format(yesterday)
            let longDate = Date.FormatStyle(date: .long, time: .omitted, locale: locale).format(yesterday)
            tap(choose, in: app)
            let yesterdayAction = app.buttons["today.selectYesterday"]
            XCTAssertEqual(yesterdayAction.label, english ? "Yesterday" : "昨天")
            tap(yesterdayAction, in: app)
            if usesAccessibilityLayout {
                XCTAssertTrue(app.navigationBars[english ? "Date" : "日期"].exists)
            }
            capture("\(screenshots)-01-Choose", app, stableSurface: yesterdayAction)
            tap(showDay, in: app)
            guard assertSelectedDayRevealed() else { return }
            XCTAssertNotEqual(title.label, todayTitle)
            XCTAssertEqual(title.label, shortDate)
            XCTAssertEqual(add.label, english ? "Add for this day" : "补记这一天")
            XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
            capture("\(screenshots)-02-Day", app, stableSurface: add)

            tap(add, in: app)
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            let occurrence = app.buttons["recap.date.open"]
            if occurrence.exists {
                revealFully(from: occurrence, through: occurrence, in: app)
                XCTAssertEqual(occurrence.value as? String, longDate)
                capture("\(screenshots)-03-Form", app, stableSurface: occurrence)
            } else {
                capture("\(screenshots)-03-Form", app, stableSurface: save)
            }
            let relaxed = app.buttons["recap.tag.Relaxed"]
            tap(relaxed, in: app)
            XCTAssertTrue(relaxed.isSelected)
            let note = "Tea after an evening walk."
            enterCalendarNote(note, language: language, screenshot: "\(screenshots)-04-Note", app: app,
                              toolbarSaveOnly: occurrence.exists)
            tap(save, in: app)
            XCTAssertTrue(add.waitForExistence(timeout: 8))
            XCTAssertEqual(title.label, shortDate)
            XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)

            selectTab("Timeline", "时间线", language: language, app: app)
            let count = app.staticTexts["timeline.resultCount"]
            reveal(count, in: app)
            XCTAssertEqual(count.label, english ? "2 moments" : "2 条记录")
            let search = revealTimelineSearch(in: app)
            tap(search, in: app)
            search.typeText("Relaxed")
            guard submitTimelineSearch(language: language, app: app) else { return }
            let result = app.buttons.matching(identifier: "moment.row").firstMatch
            let match = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                !app.keyboards.firstMatch.exists && count.exists &&
                    count.label == (english ? "1 moment" : "1 条记录") && result.isHittable
            }, object: nil)
            if XCTWaiter.wait(for: [match], timeout: 10) != .completed {
                captureFailure("\(screenshots)-timeline-result-missing", app)
                return XCTFail("The tag query must reveal the saved historical record without scrolling.")
            }
            capture("\(screenshots)-05-Timeline", app, stableSurface: result)
            tap(result, in: app)
            let savedDate = app.staticTexts["detail.occurrenceDate"]
            reveal(savedDate, in: app)
            XCTAssertTrue(savedDate.label.contains(longDate), "The Timeline detail must preserve the chosen day.")
            capture("\(screenshots)-06-Detail", app, stableSurface: savedDate)
            let savedNote = app.staticTexts["detail.note"]
            reveal(savedNote, in: app)
            XCTAssertEqual(savedNote.label, note)
            let tagLabel = english ? "Relaxed" : "放松"
            let savedTag = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", tagLabel)).firstMatch
            revealFully(from: savedTag, through: savedTag, in: app)
            XCTAssertTrue(savedTag.label.components(separatedBy: " · ").contains(tagLabel))
            capture("\(screenshots)-07-Saved-Tag", app, stableSurface: savedTag)
        }
    }

    private func tagEditorField(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "recap.newTag").firstMatch
    }

    private func enterCalendarTag(_ tag: String, screenshot: String, app: XCUIApplication) {
        tap(app.buttons["recap.customTags"], in: app)
        let field = tagEditorField(in: app)
        tap(field, in: app)
        let shortFieldHeight = field.frame.height
        field.typeText(tag)
        XCTAssertEqual(field.value as? String, tag)
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10) && keyboard.isHittable)
        let addTag = app.buttons["recap.addTagKeyboard"].firstMatch
        let save = app.buttons["recap.saveToolbar"]
        XCTAssertTrue(addTag.waitForExistence(timeout: 10) && addTag.isHittable)
        if app.buttons["recap.date.open"].exists {
            let wraps = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                field.frame.height > shortFieldHeight + 20
            }, object: nil)
            if XCTWaiter.wait(for: [wraps], timeout: 5) != .completed {
                captureFailure(screenshot + "-single-line", app)
                XCTFail("The long tag must expand the editor vertically at accessibility sizes.")
            }
        }
        XCTAssertTrue(save.isHittable && app.windows.firstMatch.frame.contains(save.frame))
        XCTAssertFalse(save.frame.intersects(keyboard.frame))
        assertToolbarTarget(save)
        let editorAboveAccessory = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            field.frame.minY >= app.navigationBars.firstMatch.frame.maxY &&
                field.frame.maxY <= addTag.frame.minY + 2
        }, object: nil)
        if XCTWaiter.wait(for: [editorAboveAccessory], timeout: 8) != .completed {
            captureFailure(screenshot + "-covered", app)
            XCTFail("The expanded tag editor must remain visible above the keyboard actions.")
        }
        XCTAssertTrue(app.staticTexts["recap.tagCount"].isHittable)
        if app.staticTexts["recap.noteCount"].exists {
            captureFailure(screenshot + "-unrelated-note-counter", app)
            XCTFail("The note counter must not appear while the tag editor owns the keyboard.")
        }
        capture(screenshot, app, stableSurface: addTag)
        addTag.tap()
        XCTAssertTrue(app.buttons["recap.tag.\(tag)"].isSelected)
    }

    private func enterCalendarNote(_ text: String, language: String, screenshot: String, app: XCUIApplication,
                                   toolbarSaveOnly: Bool = false) {
        let note = app.textViews["recap.note"]
        tap(note, in: app)
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10) && keyboard.isHittable)
        note.typeText(text)
        let count = app.staticTexts["recap.noteCount"]
        let done = app.buttons["recap.dismissKeyboard"]
        waitForStableFrame(count, requireHittable: true, message: "The note counter must stay visible while typing.")
        let expected = language == "en" ? "Private note, \(text.count) of 10,000 characters"
            : "私密备注，已输入 \(text.count) 个字符，共 10,000 个字符"
        XCTAssertEqual(count.label, expected)
        XCTAssertFalse(app.staticTexts["recap.tagCount"].exists)
        XCTAssertTrue(done.isHittable)
        XCTAssertLessThanOrEqual(count.frame.maxY, keyboard.frame.minY + 2)
        XCTAssertFalse(count.frame.intersects(done.frame))
        if toolbarSaveOnly {
            let toolbarSave = app.buttons["recap.saveToolbar"]
            XCTAssertTrue(toolbarSave.isHittable)
            XCTAssertFalse(toolbarSave.frame.intersects(keyboard.frame))
            XCTAssertFalse(app.buttons["recap.save"].exists,
                           "While typing, the keyboard accessory must not cover a second save action.")
        }
        capture(screenshot, app, stableSurface: count)
        dismissRecapKeyboard(language: language, app: app)
        XCTAssertEqual(note.value as? String, text)
        if toolbarSaveOnly { XCTAssertTrue(app.buttons["recap.save"].exists) }
        reveal(count, in: app)
        XCTAssertEqual(count.label, expected)
    }

    func testMonthReviewTagCountsFollowEditsAndDeletion() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let one = english ? "1 moment" : "1 条记录"
            let two = english ? "2 moments" : "2 条记录"
            let longTagName = "Quiet mornings and slow conversations"
            let app = makeApp(language: language)
            app.launchArguments.append("-pm-ui-test-review-comparison-fixture")
            app.launchEnvironment["PM_UI_TEST_REVIEW_LONG_TAG"] = longTagName
            app.launch()
            selectTab("Review", "回顾", language: language, app: app)
            tap(app.buttons["review.month"], in: app)

            let section = app.staticTexts["review.monthTags"]
            guard section.waitForExistence(timeout: 5) else {
                captureFailure("Month-calendar-tags-missing-\(language)", app)
                return XCTFail("A month with tagged moments must offer a tag summary.")
            }
            let connected = app.buttons["review.tag.connected"]
            let longTag = app.buttons["review.tag.quiet mornings and slow conversations"]
            reveal(connected, in: app)
            XCTAssertEqual(connected.label, english ? "Connected" : "亲密相连")
            XCTAssertEqual(connected.value as? String, one)
            XCTAssertFalse(longTag.exists, "The current month cannot list a historical tag.")

            let range = app.staticTexts["weekReview.range"]
            let currentMonth = range.label
            tap(app.buttons["review.previous"], in: app)
            let previousMonth = range.label
            XCTAssertNotEqual(previousMonth, currentMonth)
            revealFully(from: longTag, through: longTag, in: app, settleDrag: true)
            XCTAssertEqual(longTag.label, longTagName)
            XCTAssertEqual(longTag.value as? String, one)
            XCTAssertEqual(connected.value as? String, two, "The current month's use cannot count here.")
            assertToolbarTarget(longTag)
            assertAboveBottomTabBar(longTag, message: "The complete tag action must clear the tab bar.", app: app)
            capture("Month-calendar-tag-summary-\(language)", app, stableSurface: longTag)

            tap(connected, in: app)
            let clear = app.buttons["review.clearMood"]
            let records = app.buttons.matching(identifier: "weekReview.moment")
            XCTAssertTrue(clear.waitForExistence(timeout: 8))
            XCTAssertEqual(records.count, 2)
            reveal(records.firstMatch, in: app)
            capture("Month-calendar-tag-results-\(language)", app, stableSurface: records.firstMatch)
            tap(records.firstMatch, in: app)
            let note = app.staticTexts["detail.note"]
            XCTAssertEqual(note.label, "previous-month-second-entry")
            tap(app.buttons["detail.editToolbar"], in: app)
            let choice = app.buttons["recap.tag.Connected"]
            reveal(choice, in: app)
            XCTAssertTrue(choice.isSelected)
            choice.tap()
            XCTAssertFalse(choice.isSelected)
            tap(app.buttons["recap.saveToolbar"], in: app)
            XCTAssertTrue(note.waitForExistence(timeout: 8))
            goBack(app)
            XCTAssertTrue(clear.waitForExistence(timeout: 8))
            XCTAssertEqual(range.label, previousMonth)
            XCTAssertEqual(records.count, 1, "Removing a tag must update the active filter on return.")
            tap(records.firstMatch, in: app)
            XCTAssertEqual(note.label, "previous-month-first-entry")
            tap(app.buttons["detail.delete"], in: app)
            tap(app.buttons[english ? "Delete moment" : "删除记录"], in: app)

            let empty = app.staticTexts["review.tag.empty"]
            XCTAssertTrue(clear.waitForExistence(timeout: 8))
            revealFully(from: empty, through: empty, in: app)
            XCTAssertEqual(empty.label, english ? "No moments with this tag" : "没有带这个标签的记录")
            XCTAssertEqual(records.count, 0)
            XCTAssertEqual(range.label, previousMonth)
            capture("Month-calendar-tag-empty-\(language)", app, stableSurface: empty)
            XCTAssertEqual(clear.label, english ? "Back to tags" : "返回本月标签")
            tap(clear, in: app)
            reveal(longTag, in: app)
            XCTAssertFalse(connected.exists, "The previous month no longer has this tag.")
            XCTAssertEqual(longTag.value as? String, one)
            tap(app.buttons["review.next"], in: app)
            reveal(connected, in: app)
            XCTAssertEqual(range.label, currentMonth)
            XCTAssertEqual(connected.value as? String, one)
            app.terminate()
        }
    }

    func testUnfinishedDraftSurvivesTerminationAndCanBeSavedOrDiscarded() {
        for language in ["en", "zh-Hans"] {
            let english = language == "en"
            let app = makeApp(language: language)
            let add = app.buttons["today.addRecord"]
            let note = app.textViews["recap.note"]
            let resume = app.buttons["today.resumeDraft"]
            let firstNote = "Tea after a long day.\nKept the quiet."
            app.launch()
            tap(add, in: app)
            tap(app.buttons["recap.mood.Happy"], in: app)
            replaceNumber(app.textFields["recap.minutes"], with: "3", in: app)
            dismissRecapKeyboard(language: language, app: app)
            tap(note, in: app)
            note.typeText(firstNote)
            dismissRecapKeyboard(language: language, app: app)
            app.terminate()
            app.launch()

            revealFully(from: resume, through: resume, in: app)
            assertToolbarTarget(resume)
            assertAboveBottomTabBar(resume, message: "The recovery action must clear the tab bar.", app: app)
            XCTAssertEqual(resume.label, english ? "Resume draft" : "继续草稿")
            XCTAssertFalse(app.staticTexts[firstNote].exists, "Today does not preview draft notes.")
            capture("Draft-recovery-\(language)", app, stableSurface: resume)
            waitForStableFrame(resume, requireHittable: true, message: "The recovery action is ready to open.")
            resume.tap()
            guard app.buttons["recap.saveToolbar"].waitForExistence(timeout: 10) else {
                captureFailure("Draft-resume-destination-unavailable-\(language)", app)
                return XCTFail("One tap on Resume draft must open the form.")
            }
            reveal(note, in: app)
            XCTAssertEqual(note.value as? String, firstNote)
            XCTAssertEqual(app.textFields["recap.minutes"].value as? String, "3")
            XCTAssertTrue(app.buttons["recap.mood.Happy"].isSelected)
            tap(app.buttons["recap.saveToolbar"], in: app)
            XCTAssertTrue(add.waitForExistence(timeout: 10))
            app.terminate()
            app.launch()
            XCTAssertTrue(add.waitForExistence(timeout: 10))
            XCTAssertFalse(resume.exists)
            selectTab("Timeline", "时间线", language: language, app: app)
            XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, english ? "1 moment" : "1 条记录")
            let savedRow = app.buttons.matching(identifier: "moment.row").firstMatch
            revealFully(from: savedRow, through: savedRow, in: app)
            waitForStableFrame(savedRow, requireHittable: true, message: "The complete restored record is ready to open.")
            assertAboveBottomTabBar(savedRow, message: "The saved record must clear the tab bar.", app: app)
            savedRow.tap()
            let edit = app.buttons["detail.editToolbar"]
            guard edit.waitForExistence(timeout: 10) else {
                captureFailure("Draft-saved-record-destination-unavailable-\(language)", app)
                return XCTFail("One tap on the fully visible saved record must open its detail.")
            }
            let savedNote = app.staticTexts["detail.note"]
            reveal(savedNote, in: app)
            XCTAssertEqual(savedNote.label, firstNote)
            tap(edit, in: app)
            let calm = app.buttons["recap.mood.Calm"]
            revealFully(from: calm, through: calm, in: app)
            calm.tap()
            XCTAssertTrue(calm.isSelected)
            app.terminate()
            app.launch()
            revealFully(from: resume, through: resume, in: app)
            waitForStableFrame(resume, requireHittable: true, message: "The edit-draft recovery action is ready to open.")
            resume.tap()
            XCTAssertTrue(app.buttons["recap.saveToolbar"].waitForExistence(timeout: 10))
            reveal(calm, in: app)
            XCTAssertTrue(calm.isSelected)
            tap(app.buttons["recap.cancel"], in: app)
            tap(app.buttons[english ? "Discard" : "放弃"], in: app)
            XCTAssertTrue(app.buttons["detail.editToolbar"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts[english ? "Happy" : "愉悦"].exists)
            app.terminate()
            app.launch()
            XCTAssertTrue(add.waitForExistence(timeout: 10))
            XCTAssertFalse(resume.exists)
            app.terminate()
        }
    }

    // The CI profile sets device, appearance and text size.
    // Each locale gets a separate persistent test store; no normal journal is reset.
    func testScreenGallery() throws {
        for language in ["en", "zh-Hans"] {
            let app = makeApp(language: language, failFirstSave: true)
            app.launch()
            let start = app.buttons["today.startMoment"]
            XCTAssertTrue(start.waitForExistence(timeout: 15))
            XCTAssertEqual(start.label, language == "en" ? "Start a moment" : "开始记录")
            let brand = app.staticTexts["today.brand"]
            XCTAssertTrue(brand.waitForExistence(timeout: 5))
            XCTAssertEqual(brand.label, language == "en" ? "Private Moments" : "私密时刻")
            XCTAssertGreaterThanOrEqual(brand.frame.minX, app.windows.firstMatch.frame.minX)
            XCTAssertLessThanOrEqual(brand.frame.maxX, app.windows.firstMatch.frame.maxX)
            if !app.buttons["today.weekMenu"].exists {
                XCTAssertGreaterThanOrEqual(brand.frame.width, language == "en" ? 115 : 60,
                    "The brand must not collapse into an icon-sized toolbar item.")
            }
            XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0, "Each locale must use an isolated empty store.")
            let quick = app.buttons["today.quickRecord"]
            let add = app.buttons["today.addRecord"]
            for action in [start, quick, add] {
                XCTAssertGreaterThanOrEqual(action.frame.minX, app.windows.firstMatch.frame.minX, "Home action is clipped on the left.")
                XCTAssertLessThanOrEqual(action.frame.maxX, app.windows.firstMatch.frame.maxX, "Home action is clipped on the right.")
                XCTAssertGreaterThanOrEqual(action.frame.height, 44, "Home action needs an accessible target height.")
            }
            XCTAssertTrue(start.isHittable, "The primary action must be usable on the first screen.")
            XCTAssertLessThan(start.frame.maxY, app.buttons["today.addRecord"].frame.minY,
                "The cover should present the primary action before the secondary action.")
            let weekMenu = app.buttons["today.weekMenu"]
            let usesAccessibilityLayout = weekMenu.exists
            if usesAccessibilityLayout {
                XCTAssertEqual(add.label, language == "en" ? "Add past moment" : "补记")
                for action in [start, quick, add] {
                    XCTAssertTrue(action.isHittable)
                    assertAboveBottomTabBar(action, message: "Each full Home action must fit on the first screen.", app: app)
                }
            }
            capture("Today-\(language)", app)
            if weekMenu.exists {
                verifyWeekMenu(weekMenu, language: language, in: app)
            }
            tap(app.buttons["today.addRecord"], in: app)
            let quickSave = app.buttons["recap.saveToolbar"]
            XCTAssertTrue(quickSave.isHittable, "Saving must be reachable without scrolling the form.")
            XCTAssertEqual(quickSave.label, language == "en" ? "Save privately" : "私密保存")
            assertToolbarTarget(quickSave)
            capture("Manual-top-\(language)", app)
            let datePanel = app.buttons["recap.date.open"]
            if datePanel.exists {
                tap(datePanel, in: app)
                capture("Manual-date-picker-\(language)", app)
                tap(app.buttons["recap.date.done"], in: app)
            }
            revealFully(from: app.textFields["recap.minutes"], through: app.textFields["recap.seconds"], in: app)
            for field in [app.textFields["recap.minutes"], app.textFields["recap.seconds"]] {
                XCTAssertGreaterThanOrEqual(field.frame.minX, app.windows.firstMatch.frame.minX, "Timing input is clipped on the left.")
                XCTAssertLessThanOrEqual(field.frame.maxX, app.windows.firstMatch.frame.maxX, "Timing input is clipped on the right.")
            }
            capture("Manual-duration-\(language)", app)
            tap(app.buttons["recap.cancel"], in: app)
            XCTAssertTrue(start.waitForExistence(timeout: 10), "Untouched manual entry should close directly.")
            checkManualNoteDraft(language: language, expanded: usesAccessibilityLayout, app: app)
            tap(start, in: app)
            capture("Session-\(language)", app)
            reveal(app.buttons["session.finish"], in: app)
            capture("Session-controls-\(language)", app)
            tap(app.buttons["session.cancel"], in: app)
            let discard = language == "en" ? "Discard" : "放弃"
            let keep = language == "en" ? "Keep going" : "继续记录"
            captureVisibleConfirmation("Session-discard-confirm-\(language)", keep: keep, discard: discard, app: app)
            cancelConfirmation(keep, destructiveAction: discard, in: app)
            XCTAssertEqual(app.buttons["session.pauseResume"].label, language == "en" ? "Pause" : "暂停",
                "Keeping the timer must leave it running.")
            tap(app.buttons["session.finish"], in: app)
            capture("Recap-top-\(language)", app)
            revealFully(from: app.staticTexts["recap.kind.title"], through: app.buttons["recap.kind.Solo"], in: app)
            capture("Recap-kind-\(language)", app)
            revealFully(from: app.staticTexts["recap.rating.title"], through: app.buttons["recap.rating.5"], in: app)
            capture("Recap-rating-\(language)", app)
            revealFully(from: app.buttons["recap.save"], through: app.buttons["recap.save"], in: app)
            capture("Recap-controls-\(language)", app)
            tap(app.buttons["recap.save"], in: app)
            recoverFailedSave(language: language, captureScenes: true, app: app)
            tap(app.buttons["recap.saveToolbar"], in: app)
            XCTAssertTrue(start.waitForExistence(timeout: 10))
            if weekMenu.exists {
                revealFully(from: app.staticTexts["today.brand"], through: app.staticTexts["today.brand"], in: app)
            }
            capture("Today-saved-\(language)", app)
            let savedRow = app.buttons.matching(identifier: "moment.row").firstMatch
            reveal(savedRow, in: app)
            XCTAssertTrue(savedRow.isHittable, "A saved record must be reachable below the cover.")
            capture("Today-record-\(language)", app, stableSurface: savedRow)
            tap(app.buttons["today.chooseDate"], in: app)
            capture("Calendar-\(language)", app)
            tap(app.buttons["today.applyDate"], in: app)
            capture("Today-filtered-\(language)", app)
            tap(app.buttons["today.clearDateFilter"], in: app)
            app.windows.firstMatch.swipeUp()
            app.windows.firstMatch.swipeUp()
            capture("Today-summary-\(language)", app)
            selectTab("Timeline", "时间线", language: language, app: app)
            checkTimelineSearch(language: language, app: app)
            // Lazy rows outside the large-text viewport are not a record count.
            let total = app.staticTexts["timeline.resultCount"]
            reveal(total, in: app)
            XCTAssertEqual(total.label, language == "en" ? "1 moment" : "1 条记录",
                "Failure and retry must persist exactly one entry.")
            chooseMomentFilter(language == "en" ? "Solo" : "独自", in: app)
            XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
            let noMatches = app.staticTexts[language == "en" ? "No matching moments" : "没有找到匹配记录"]
            reveal(noMatches, in: app)
            capture("Timeline-filter-empty-\(language)", app)
            tap(app.buttons["timeline.clearFilters"], in: app)
            XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)
            XCTAssertFalse(app.buttons["timeline.clearFilters"].exists)
            tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
            let edit = app.buttons["detail.editToolbar"]
            XCTAssertTrue(edit.isHittable, "Details must offer editing without scrolling past the note.")
            assertToolbarTarget(edit)
            XCTAssertEqual(edit.label, language == "en" ? "Edit reflection" : "编辑感受")
            capture("Detail-top-\(language)", app)
            revealFully(from: app.buttons["detail.edit"], through: app.buttons["detail.delete"], in: app)
            capture("Detail-controls-\(language)", app)
            goBack(app)
            selectTab("Settings", "设置", language: language, app: app)
            capture("Settings-top-\(language)", app)
            let countTitle = app.staticTexts["settings.savedCountTitle"]
            let countValue = app.staticTexts["settings.savedCount"]
            if usesAccessibilityLayout {
                assertAboveBottomTabBar(countTitle, message: "Settings should initially show the saved-record label.", app: app)
                assertAboveBottomTabBar(countValue, message: "Settings should initially show the saved-record count.", app: app)
            }
            revealFully(from: countTitle, through: countValue, in: app)
            capture("Settings-values-\(language)", app)
            XCTAssertEqual(countTitle.label, language == "en" ? "Saved moments" : "已保存的记录")
            assertValueLayout(title: countTitle, value: countValue, stacked: usesAccessibilityLayout)
            revealFully(from: app.staticTexts["settings.footer"], through: app.staticTexts["settings.footer"], in: app)
            capture("Settings-bottom-\(language)", app)
            let exportAction = app.buttons["settings.export"]
            revealFully(from: exportAction, through: exportAction, in: app)
            tap(exportAction, in: app)
            let warning = app.alerts.firstMatch
            XCTAssertTrue(warning.waitForExistence(timeout: 5))
            capture("Backup-warning-\(language)", app)
            assertExportWarning(warning, language: language, app: app)
            tap(warning.buttons[language == "en" ? "Cancel" : "取消"], in: app)
            tap(app.buttons["settings.lock"], in: app)
            // Simulator policy evaluation may remain pending rather than fail
            // immediately. Exercise a real background handoff after the request,
            // without an authentication-success fixture or assumed prompt state.
            // Activate a real second app: Home events may leave this app in the
            // foreground on hosted iPad Simulators. No system setting is changed.
            let systemSettings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
            systemSettings.activate()
            guard systemSettings.wait(for: .runningForeground, timeout: 10) else {
                captureFailure("System-settings-foreground-unavailable-\(language)", app)
                return XCTFail("System Settings must actually receive the foreground.")
            }
            let backgrounded = app.state == .runningBackgroundSuspended ||
                app.wait(for: .runningBackground, timeout: 30) ||
                app.wait(for: .runningBackgroundSuspended, timeout: 2)
            guard backgrounded else {
                print("Authentication exit state raw value: \(app.state.rawValue); locale: \(language).")
                captureFailure("Lock-background-unavailable-\(language)", app)
                return XCTFail("Authentication exit must reach a real running background state.")
            }
            print("Verified system Settings foreground handoff. Locale: \(language).")
            app.activate()
            let lock = app.buttons["settings.lock"]
            reveal(lock, in: app)
            let recovered = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: lock)
            XCTAssertEqual(XCTWaiter.wait(for: [recovered], timeout: 10), .completed)
            XCTAssertTrue(lock.staticTexts[language == "en" ? "Off" : "关闭"].exists)
            XCTAssertFalse(lock.staticTexts[language == "en" ? "On" : "开启"].exists)
            let lockTitle = lock.staticTexts["settings.lockTitle"]
            let lockValue = lock.staticTexts[language == "en" ? "Off" : "关闭"]
            revealFully(from: lockTitle, through: lockValue, in: app)
            XCTAssertEqual(lockTitle.label, language == "en" ? "Lock journal" : "锁定日记")
            assertValueLayout(title: lockTitle, value: lockValue, stacked: usesAccessibilityLayout)
            print("Verified fully visible lock title and value. Locale: \(language).")
            captureSystem("Lock-recovery-\(language)", app)
            app.terminate()
        }
    }

    private func verifyWeekMenu(_ menu: XCUIElement, language: String, in app: XCUIApplication) {
        func openMenu() {
            revealFully(from: menu, through: menu, in: app)
            waitForStableFrame(menu, requireHittable: true, message: "The entire week menu trigger must be ready for one tap.")
            assertAboveBottomTabBar(menu, message: "The week menu must be above the bottom tab bar.", app: app)
            menu.tap()
        }

        openMenu()
        let currentDay = app.descendants(matching: .any).matching(identifier: "today.week.current").firstMatch
        let today = language == "en" ? "Today" : "今天"
        guard currentDay.waitForExistence(timeout: 8), currentDay.isHittable, currentDay.label.hasPrefix(today) else {
            captureFailure("Week-menu-today-missing-\(language)", app)
            return XCTFail("Opening the menu must show the localized Today action without scrolling.")
        }
        let otherDay = app.buttons.matching(identifier: "today.weekday").firstMatch
        XCTAssertTrue(otherDay.waitForExistence(timeout: 8) && otherDay.isHittable)
        XCTAssertLessThan(currentDay.frame.minY, otherDay.frame.minY)
        capture("Week-menu-\(language)", app, stableSurface: currentDay)
        currentDay.tap()

        let clear = app.buttons["today.clearDateFilter"]
        let title = app.staticTexts["today.dateFilterTitle"]
        XCTAssertTrue(clear.waitForExistence(timeout: 8))
        XCTAssertTrue(title.exists)
        let todayTitle = title.label
        openMenu()
        XCTAssertTrue(otherDay.waitForExistence(timeout: 8) && otherDay.isHittable)
        otherDay.tap()
        XCTAssertTrue(clear.waitForExistence(timeout: 8))
        XCTAssertNotEqual(title.label, todayTitle)
        tap(clear, in: app)
        XCTAssertFalse(clear.exists)
        XCTAssertEqual(title.label, language == "en" ? "Recent moments" : "最近记录")
    }

    func testIPadRotationContinuity() throws {
        runRotationContinuity(languages: ["en", "zh-Hans"], usingSystemReference: true)
    }

    func testIPadColdEnglishRotationContinuity() throws {
        runRotationContinuity(languages: ["en"], usingSystemReference: false)
    }

    func testIPadColdChineseRotationContinuity() throws {
        runRotationContinuity(languages: ["zh-Hans"], usingSystemReference: false)
    }

    private func runRotationContinuity(languages: [String], usingSystemReference: Bool) {
        XCTAssertEqual(UIDevice.current.userInterfaceIdiom, .pad, "This method requires the explicit iPad profile.")
        if !usingSystemReference {
            // Each cold method must be selected alone in a fresh CI job. A
            // second locale in the same process cannot establish cold rotation.
            XCTAssertEqual(languages.count, 1)
            XCTAssertEqual(XCUIApplication().state, .notRunning)
            print("Cold rotation entry: app not running; no system reference activation; locale: \(languages[0]).")
        }
        for language in languages {
            let app = makeApp(language: language)
            app.launch()
            if usingSystemReference {
                prepareRotationReference(language: language, app: app)
            }
            rotateInterface(.portrait, stage: "initial", language: language, app: app)
            createRotatingDraft(language: language, app: app)
            inspectRotatingNavigation(language: language, app: app)
            inspectRotatingPausedTimer(language: language, app: app)
            assertRotationRecordAfterRelaunch(language: language, app: app)
            print("Verified iPad rotation continuity. Locale: \(language).")
            app.terminate()
        }
    }

    private func prepareRotationReference(language: String, app: XCUIApplication) {
        // Compare a real independent system app before creating any draft. An
        // empty Simulator Control Center cannot establish rotation-lock state.
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.activate()
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 10))
        let window = settings.windows.firstMatch
        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            XCUIDevice.shared.orientation = orientation
            let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard window.exists else { return false }
                let frame = window.frame
                return frame.width > 0 && frame.height > 0 &&
                    (orientation.isLandscape ? frame.width > frame.height : frame.height > frame.width)
            }, object: nil)
            guard XCTWaiter.wait(for: [changed], timeout: 20) == .completed else {
                print("System reference rotation unavailable. Locale: \(language); requested: \(orientation.rawValue); observed device: \(XCUIDevice.shared.orientation.rawValue); frame: \(window.frame).")
                captureFailure("Rotation-reference-unavailable-\(orientation.rawValue)-\(language)", settings)
                return XCTFail("The independent system reference must rotate before app continuity can be assessed.")
            }
            waitForStableFrame(window, message: "The system reference window must settle.")
            print("Verified system reference geometry. Locale: \(language); device: \(orientation.rawValue); frame: \(window.frame).")
            if orientation.isLandscape {
                captureSystem("Rotation-reference-landscape-\(language)", settings)
            }
        }
        app.activate()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        XCTAssertTrue(app.buttons["today.addRecord"].waitForExistence(timeout: 10))
    }

    func testIPadWindowResizeContinuity() throws {
        guard enableIPadWindowedApps() else { return }

        let app = makeApp()
        app.launch()
        let window = app.windows.firstMatch
        waitForStableFrame(window, message: "The real app window must settle before resizing.")
        let wide = window.frame
        XCTAssertGreaterThanOrEqual(wide.width, 700, "A wide starting window is required.")
        tap(app.buttons["today.addRecord"], in: app)
        replaceNumber(app.textFields["recap.minutes"], with: "3", in: app)
        dismissRecapKeyboard(language: "en", app: app)
        replaceNumber(app.textFields["recap.seconds"], with: "8", in: app)
        dismissRecapKeyboard(language: "en", app: app)
        let note = app.textViews["recap.note"]
        tap(note, in: app)
        note.typeText(rotationNote)
        dismissRecapKeyboard(language: "en", app: app)
        captureSystem("Window-resize-wide", app)

        let firstWindow = try resizeIPadWindow(app, targetWidth: wide.width * 0.76, name: "first-drag")
        // Leaving maximized mode can land on the system's default floating size.
        // Measure that step, then use the floating grabber to reach medium width.
        let medium = firstWindow.width > wide.width * 0.86
            ? try resizeIPadWindow(app, targetWidth: wide.width * 0.76, name: "medium")
            : firstWindow
        assertRotationDraft(app)
        let narrow = try resizeIPadWindow(app, targetWidth: wide.width * 0.50, name: "narrow")
        assertRotationDraft(app)
        XCTAssertTrue((wide.width * 0.65...wide.width * 0.86).contains(medium.width))
        XCTAssertLessThanOrEqual(narrow.width, wide.width * 0.60)
        XCTAssertGreaterThanOrEqual(medium.width - narrow.width, 48)

        tap(app.buttons["recap.saveToolbar"], in: app)
        selectTab("Timeline", "时间线", language: "en", app: app)
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        let detailWide = try resizeIPadWindow(app, targetWidth: wide.width, name: "detail-wide")
        XCTAssertGreaterThanOrEqual(detailWide.width, wide.width * 0.85)
        XCTAssertEqual(app.staticTexts["detail.note"].label, rotationNote)
        returnFromRotatingDetail(app)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")

        selectTab("Today", "今天", language: "en", app: app)
        tap(app.buttons["today.startMoment"], in: app)
        let pause = app.buttons["session.pauseResume"]
        tap(pause, in: app)
        XCTAssertEqual(pause.label, "Resume")
        let duration = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@", "Session duration ")
        ).firstMatch
        XCTAssertTrue(duration.exists)
        let pausedDuration = duration.label
        let pausedNarrow = try resizeIPadWindow(app, targetWidth: narrow.width, name: "paused-narrow")
        XCTAssertLessThanOrEqual(pausedNarrow.width, wide.width * 0.60)
        XCTAssertEqual(duration.label, pausedDuration)
        XCTAssertEqual(pause.label, "Resume")
        reveal(pause, in: app)
        XCTAssertTrue(pause.isHittable)
    }

    func testIPadWindowResizeWithKeyboard() throws {
        guard enableIPadWindowedApps(scrollSidebar: true) else { return }
        let app = makeApp()
        app.launch()
        let window = app.windows.firstMatch
        waitForStableFrame(window, message: "The real app window must settle before resizing.")
        let wide = window.frame
        XCTAssertGreaterThanOrEqual(wide.width, 700)
        tap(app.buttons["today.addRecord"], in: app)
        XCTAssertTrue(app.buttons["recap.date.open"].exists, "The form must use its accessibility text layout.")

        let start = try resizeIPadWindow(app, targetWidth: wide.width * 0.61, name: "keyboard-entry",
                                         targetHeight: wide.height * 0.66)
        XCTAssertLessThanOrEqual(start.width, wide.width * 0.68)
        let note = app.textViews["recap.note"]
        tap(note, in: app)
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10) && keyboard.isHittable)
        note.typeText(rotationNote)
        XCTAssertEqual(note.value as? String, rotationNote)
        XCTAssertTrue(keyboard.isHittable)
        captureSystem("Window-keyboard-before-drag", app)

        let narrowed = try resizeIPadWindow(app, targetWidth: wide.width * 0.49, name: "keyboard-narrow",
                                            keyboard: keyboard)
        XCTAssertLessThanOrEqual(narrowed.width, wide.width * 0.58)
        XCTAssertEqual(note.value as? String, rotationNote)
        if !keyboard.isHittable {
            print("The system dismissed the software keyboard during the window drag.")
            tap(note, in: app)
        }
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10) && keyboard.isHittable)
        XCTAssertEqual(note.value as? String, rotationNote)
        let save = app.buttons["recap.saveToolbar"]
        XCTAssertTrue(save.isEnabled && save.isHittable && window.frame.contains(save.frame))
        XCTAssertFalse(save.frame.intersects(keyboard.frame), "The keyboard must leave Save unobstructed.")
        assertToolbarTarget(save)
        captureSystem("Window-keyboard-save-reachable", app)
        save.tap()

        selectTab("Timeline", "时间线", language: "en", app: app)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        let savedNote = app.staticTexts["detail.note"]
        reveal(savedNote, in: app)
        XCTAssertEqual(savedNote.label, rotationNote)
        captureSystem("Window-keyboard-saved-note", app)
    }

    func testIPadQuickJournalWindowContinuity() throws {
        guard enableIPadWindowedApps(scrollSidebar: true) else { return }
        let app = makeApp()
        app.launch()
        prepareRotationReference(language: "en", app: app)
        rotateInterface(.landscapeLeft, stage: "journal-home", language: "en", app: app)

        let quick = app.buttons["today.quickRecord"]
        let save = app.buttons["recap.saveToolbar"]
        let addTags = app.buttons["detail.addTags"]
        XCTAssertTrue(quick.isHittable)
        capture("Pad-journal-01-landscape-home", app, stableSurface: quick)
        tap(quick, in: app)
        capture("Pad-journal-02-landscape-quick", app, stableSurface: save)
        tap(save, in: app)
        XCTAssertTrue(addTags.waitForExistence(timeout: 10) && addTags.isHittable)
        tap(addTags, in: app)

        rotateInterface(.portrait, stage: "journal-tag-entry", language: "en", app: app)
        try verifyNarrowIPadJournal(in: app)
    }

    func testIPadJournalTagEditorInPortraitWindow() throws {
        guard enableIPadWindowedApps(scrollSidebar: true) else { return }
        XCUIDevice.shared.orientation = .portrait
        let app = makeApp()
        app.launch()
        let window = app.windows.firstMatch
        waitForStableFrame(window, message: "The portrait window must settle before resizing.")
        XCTAssertGreaterThan(window.frame.height, window.frame.width)
        tap(app.buttons["today.quickRecord"], in: app)
        tap(app.buttons["recap.saveToolbar"], in: app)
        tap(app.buttons["detail.addTags"], in: app)
        try verifyNarrowIPadJournal(in: app)
    }

    func testIPadJournalKeyboardContinuity() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = makeApp()
        app.launch()
        rotateInterface(.portrait, stage: "journal-keyboard-start", language: "en", app: app)
        let rotated = verifyLiveJournalRotation(in: app)
        app.buttons["recap.dismissKeyboard"].tap()
        guard enableIPadWindowedApps(scrollSidebar: true) else { return }
        app.activate()
        try verifyLiveJournalResize(in: app, expected: rotated)
    }

    func testIPadJournalKeyboardRotation() {
        XCUIDevice.shared.orientation = .portrait
        let app = makeApp()
        app.launch()
        rotateInterface(.portrait, stage: "journal-keyboard-start", language: "en", app: app)
        let rotated = verifyLiveJournalRotation(in: app)
        commitLiveJournalTag(rotated.tag, in: app)
        focusLiveJournalField(app.textViews["recap.note"], expecting: rotated.note, in: app)
        saveAndCheckLiveJournal(note: rotated.note, tag: rotated.tag, in: app)
    }

    func testIPadJournalKeyboardResize() throws {
        XCUIDevice.shared.orientation = .portrait
        guard enableIPadWindowedApps(scrollSidebar: true) else { return }
        let app = makeApp()
        app.launch()
        tap(app.buttons["today.addRecord"], in: app)
        typeLiveJournalText(liveJournalNote, in: app.textViews["recap.note"], app: app)
        app.buttons["recap.dismissKeyboard"].tap()
        tap(app.buttons["recap.customTags"], in: app)
        typeLiveJournalText(liveJournalTag, in: tagEditorField(in: app), app: app)
        app.buttons["recap.dismissKeyboard"].tap()
        try verifyLiveJournalResize(in: app, expected: (note: liveJournalNote, tag: liveJournalTag))
    }

    private func verifyLiveJournalRotation(in app: XCUIApplication) -> (note: String, tag: String) {
        tap(app.buttons["today.addRecord"], in: app)
        if app.buttons["recap.date.open"].exists {
            // Confirm the simulator will rotate this window before testing keyboard-held rotation.
            rotateInterface(.landscapeLeft, stage: "journal-rotation-readiness", language: "en", app: app,
                            retryUnappliedRotation: true)
            rotateInterface(.portrait, stage: "journal-rotation-readiness-return", language: "en", app: app,
                            retryUnappliedRotation: true)
        }

        let note = app.textViews["recap.note"]
        let noteCount = app.staticTexts["recap.noteCount"]
        let tagCount = app.staticTexts["recap.tagCount"]
        typeLiveJournalText(liveJournalNote, in: note, app: app)
        captureSystem("Pad-journal-live-note-before-rotation", app)
        rotateInterface(.landscapeLeft, stage: "journal-active-note", language: "en", app: app,
                        retryUnappliedRotation: true)
        assertNoteEditorAboveKeyboard(note, counter: noteCount, stage: "landscape", in: app)
        let rotatedNote = assertLiveKeyboardInput(in: app, field: note, counter: noteCount, otherCounter: tagCount,
                                                  previous: liveJournalNote, key: "x", screenshot: "Pad-journal-live-note-landscape")
        app.buttons["recap.dismissKeyboard"].tap()

        tap(app.buttons["recap.customTags"], in: app)
        let tag = tagEditorField(in: app)
        typeLiveJournalText(liveJournalTag, in: tag, app: app)
        captureSystem("Pad-journal-live-tag-before-rotation", app)
        rotateInterface(.portrait, stage: "journal-active-tag", language: "en", app: app,
                        retryUnappliedRotation: true)
        let rotatedTag = assertLiveKeyboardInput(in: app, field: tag, counter: tagCount, otherCounter: noteCount,
                                                 previous: liveJournalTag, key: "x", screenshot: "Pad-journal-live-tag-portrait")
        return (rotatedNote, rotatedTag)
    }

    private func verifyLiveJournalResize(in app: XCUIApplication, expected: (note: String, tag: String)) throws {
        let window = app.windows.firstMatch
        waitForStableFrame(window, message: "The journal window must settle before the first system drag.")
        let wide = window.frame
        XCTAssertGreaterThanOrEqual(wide.width, 700)
        XCTAssertGreaterThan(wide.height, wide.width)
        let entry = try resizeIPadWindow(app, targetWidth: wide.width * 0.61, name: "journal-live-entry",
                                         targetHeight: wide.height * 0.66)
        XCTAssertLessThanOrEqual(entry.width, wide.width * 0.68)

        let keyboard = app.keyboards.firstMatch
        let tag = tagEditorField(in: app)
        let note = app.textViews["recap.note"]
        let noteCount = app.staticTexts["recap.noteCount"]
        let tagCount = app.staticTexts["recap.tagCount"]
        focusLiveJournalField(tag, expecting: expected.tag, in: app)
        let tagBeforeDrag = try markCurrentInsertionPoint(in: tag, preserving: expected.tag)
        let narrow = try resizeIPadWindow(app, targetWidth: wide.width * 0.49, name: "journal-live-tag",
                                          keyboard: keyboard)
        XCTAssertLessThanOrEqual(narrow.width, wide.width * 0.58)
        let savedTag = assertLiveKeyboardInput(in: app, field: tag, counter: tagCount, otherCounter: noteCount,
                                               previous: tagBeforeDrag, key: "y", afterMarkedInsertionPoint: true,
                                               screenshot: "Pad-journal-live-tag-narrow")
        commitLiveJournalTag(savedTag, in: app)

        focusLiveJournalField(note, expecting: expected.note, in: app)
        assertNoteEditorAboveKeyboard(note, counter: noteCount, stage: "narrow", in: app)
        let noteBeforeDrag = try markCurrentInsertionPoint(in: note, preserving: expected.note)
        let expanded = try resizeIPadWindow(app, targetWidth: wide.width * 0.75, name: "journal-live-note",
                                            keyboard: keyboard)
        XCTAssertGreaterThanOrEqual(expanded.width - narrow.width, 48)
        assertNoteEditorAboveKeyboard(note, counter: noteCount, stage: "expanded", in: app)
        let finalNote = assertLiveKeyboardInput(in: app, field: note, counter: noteCount, otherCounter: tagCount,
                                                previous: noteBeforeDrag, key: "y", afterMarkedInsertionPoint: true,
                                                screenshot: "Pad-journal-live-note-expanded")
        saveAndCheckLiveJournal(note: finalNote, tag: savedTag, in: app)
    }

    private func typeLiveJournalText(_ text: String, in field: XCUIElement, app: XCUIApplication) {
        tap(field, in: app)
        waitForStableFrame(app.keyboards.firstMatch, requireHittable: true,
                           message: "The software keyboard must be usable before entering text.")
        field.typeText(text)
        XCTAssertEqual(field.value as? String, text)
    }

    private func focusLiveJournalField(_ field: XCUIElement, expecting text: String, in app: XCUIApplication) {
        tap(field, in: app)
        waitForStableFrame(app.keyboards.firstMatch, requireHittable: true,
                           message: "The software keyboard must be usable after returning to the editor.")
        XCTAssertEqual(field.value as? String, text)
    }

    private func commitLiveJournalTag(_ tag: String, in app: XCUIApplication) {
        let addTag = app.buttons["recap.addTagKeyboard"].firstMatch
        XCTAssertTrue(addTag.isHittable)
        addTag.tap()
        XCTAssertTrue(app.buttons["recap.tag.\(tag)"].isSelected)
    }

    private func saveAndCheckLiveJournal(note: String, tag: String, in app: XCUIApplication) {
        let save = app.buttons["recap.saveToolbar"]
        XCTAssertTrue(save.isEnabled && save.isHittable && app.windows.firstMatch.frame.contains(save.frame))
        XCTAssertFalse(save.frame.intersects(app.keyboards.firstMatch.frame))
        save.tap()

        selectTab("Timeline", "时间线", language: "en", app: app)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        let savedNote = app.staticTexts["detail.note"]
        reveal(savedNote, in: app)
        XCTAssertEqual(savedNote.label, note)
        capture("Pad-journal-live-saved-record", app, stableSurface: savedNote)
        let savedTags = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", tag)).firstMatch
        reveal(savedTags, in: app)
        XCTAssertTrue(savedTags.label.components(separatedBy: " · ").contains(tag))
        capture("Pad-journal-live-saved-tags", app, stableSurface: savedTags)
    }

    private func assertNoteEditorAboveKeyboard(_ note: XCUIElement, counter: XCUIElement, stage: String,
                                              in app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard note.exists, note.isHittable, counter.isHittable, keyboard.isHittable else { return false }
            let field = note.frame
            let top = app.navigationBars.firstMatch.frame.maxY
            let lowerEdge = min(counter.frame.minY, keyboard.frame.minY, app.windows.firstMatch.frame.maxY)
            return !field.isEmpty && field.minY >= top - 2 && field.maxY <= lowerEdge + 2
        }, object: nil)
        if XCTWaiter.wait(for: [visible], timeout: 10) != .completed {
            captureFailure("Pad-journal-live-note-\(stage)-obscured", app)
            XCTFail("The focused note editor must be fully visible between the navigation bar and keyboard controls.")
        }
    }

    private func markCurrentInsertionPoint(in field: XCUIElement, preserving previous: String) throws -> String {
        // Reopening a field may place the caret anywhere. Mark its actual position before dragging.
        field.typeText("z")
        let marked = try XCTUnwrap(field.value as? String)
        XCTAssertEqual(marked.count, previous.count + 1)
        XCTAssertEqual(marked.replacingOccurrences(of: "z", with: "", options: .caseInsensitive), previous)
        return marked
    }

    private func assertLiveKeyboardInput(in app: XCUIApplication, field: XCUIElement, counter: XCUIElement,
                                         otherCounter: XCUIElement, previous: String, key: String,
                                         afterMarkedInsertionPoint: Bool = false,
                                         screenshot: String) -> String {
        let keyboard = app.keyboards.firstMatch
        let character = keyboard.keys.matching(NSPredicate(format: "label ==[c] %@", key)).firstMatch
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            keyboard.exists && keyboard.isHittable && character.exists && character.isHittable && counter.isHittable
        }, object: nil)
        if XCTWaiter.wait(for: [ready], timeout: 10) != .completed {
            captureFailure(screenshot + "-no-live-keyboard", app)
            XCTFail("The software keyboard, the \(key) key and the original field's counter must be reachable after the transition.")
            return previous
        }
        XCTAssertEqual(field.value as? String, previous)
        XCTAssertFalse(otherCounter.exists)
        var insertionPoint = previous.endIndex
        if afterMarkedInsertionPoint {
            guard let marker = previous.firstIndex(where: { $0 == "z" || $0 == "Z" }) else {
                XCTFail("The pre-drag input must contain the insertion marker.")
                return previous
            }
            insertionPoint = previous.index(after: marker)
        }
        let prefix = previous[..<insertionPoint]
        let suffix = previous[insertionPoint...]
        let expected = [key, key.uppercased()].map { "\(prefix)\($0)\(suffix)" }
        // Tap a system key without refocusing the field or using element.typeText.
        character.tap()
        let entered = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let value = field.value as? String else { return false }
            return expected.contains(value)
        }, object: nil)
        if XCTWaiter.wait(for: [entered], timeout: 6) != .completed {
            captureFailure(screenshot + "-key-did-not-reach-field", app)
            XCTFail("The original field must receive the new character at the insertion point without another tap.")
            return previous
        }
        captureSystem(screenshot, app)
        // The iPad can show uppercase keycaps even when a tap inserts lowercase.
        return field.value as? String ?? previous
    }

    private func verifyNarrowIPadJournal(in app: XCUIApplication) throws {
        let window = app.windows.firstMatch
        let save = app.buttons["recap.saveToolbar"]
        let tag = "Weekend"
        let savedTag = app.staticTexts[tag]
        let wide = window.frame
        XCTAssertGreaterThanOrEqual(wide.width, 700)
        let entry = try resizeIPadWindow(app, targetWidth: wide.width * 0.61, name: "journal-input",
                                         targetHeight: wide.height * 0.66)
        XCTAssertLessThanOrEqual(entry.width, wide.width * 0.68)
        let field = tagEditorField(in: app)
        tap(field, in: app)
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10) && keyboard.isHittable)
        field.typeText(tag)
        XCTAssertEqual(field.value as? String, tag)
        waitForStableFrame(window, message: "The typing window must settle before the system resize.")
        captureSystem("Pad-journal-03-typed-before-resize", app)

        let narrowed = try resizeIPadWindow(app, targetWidth: wide.width * 0.49, name: "journal-narrow",
                                         keyboard: keyboard)
        XCTAssertGreaterThanOrEqual(entry.width - narrowed.width, 48)
        XCTAssertLessThanOrEqual(narrowed.width, wide.width * 0.58)
        XCTAssertEqual(field.value as? String, tag)
        if !keyboard.isHittable { tap(field, in: app) }
        let addTag = app.buttons["recap.addTagKeyboard"].firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 10) && keyboard.isHittable)
        XCTAssertTrue(addTag.waitForExistence(timeout: 10) && addTag.isHittable)
        XCTAssertTrue(save.isHittable && window.frame.contains(save.frame))
        XCTAssertFalse(save.frame.intersects(keyboard.frame))
        capture("Pad-journal-04-narrow-keyboard", app, stableSurface: addTag)
        addTag.tap()
        XCTAssertTrue(app.buttons["recap.tag.\(tag)"].isSelected)
        tap(save, in: app)
        XCTAssertTrue(savedTag.waitForExistence(timeout: 10))
        goBack(app)

        selectTab("Timeline", "时间线", app: app)
        let search = revealTimelineSearch(in: app)
        tap(search, in: app)
        search.typeText(tag)
        guard submitTimelineSearch(language: "en", app: app) else { return }
        let result = app.buttons.matching(identifier: "moment.row").firstMatch
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")
        XCTAssertTrue(result.label.contains(tag))
        reveal(result, in: app)
        capture("Pad-journal-05-narrow-timeline", app, stableSurface: result)
        tap(result, in: app)
        XCTAssertTrue(savedTag.waitForExistence(timeout: 10))
        returnFromRotatingDetail(app)
        XCTAssertEqual(app.searchFields.firstMatch.value as? String, tag)
        tap(app.buttons["timeline.clearFilters"], in: app)
        tap(app.buttons["timeline.dateAndTag"], in: app)
        tap(app.buttons["timeline.tagFilter"], in: app)
        let tagOption = app.buttons["timeline.tags.option.\(tag)"]
        tap(tagOption, in: app)
        XCTAssertTrue(tagOption.isSelected)
        capture("Pad-journal-06-narrow-tags", app, stableSurface: tagOption)
        tap(app.buttons["timeline.tags.done"], in: app)
        tap(app.buttons["timeline.dateAndTag.apply"], in: app)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")

        selectTab("Review", "回顾", app: app)
        tap(app.buttons["review.month"], in: app)
        let choose = app.buttons["review.calendar.chooseDay"]
        if choose.exists { tap(choose, in: app) }
        let today = Calendar.current.component(.day, from: .now)
        let day = app.buttons["review.calendar.day.\(today)"]
        reveal(day, in: app)
        XCTAssertEqual(day.value as? String, "1 moment")
        capture("Pad-journal-07-narrow-calendar", app, stableSurface: day)
        tap(day, in: app)
        let calendarAdd = app.buttons["review.calendar.addMoment"]
        tap(calendarAdd, in: app)
        let calendarTag = "Quiet morning reflections with warm tea and an open window"
        enterCalendarTag(calendarTag, screenshot: "Pad-journal-09-calendar-entry-keyboard", app: app)
        enterCalendarNote("A quiet entry", language: "en", screenshot: "Pad-journal-09-note-keyboard", app: app)
        tap(save, in: app)
        XCTAssertTrue(calendarAdd.waitForExistence(timeout: 8))
        let dayRecords = app.buttons.matching(identifier: "weekReview.moment")
        XCTAssertEqual(dayRecords.count, 2)
        let clear = app.buttons["review.clearMood"]
        tap(clear, in: app)
        let monthTag = app.buttons["review.tag.\(calendarTag.lowercased())"]
        revealFully(from: monthTag, through: monthTag, in: app)
        XCTAssertEqual(monthTag.value as? String, "1 moment")
        tap(monthTag, in: app)
        XCTAssertEqual(dayRecords.count, 1)
        reveal(dayRecords.firstMatch, in: app)
        capture("Pad-journal-10-narrow-month-tag", app, stableSurface: dayRecords.firstMatch)
        tap(clear, in: app)
        if choose.exists { tap(choose, in: app) }
        tap(day, in: app)
        let record = app.buttons.matching(identifier: "weekReview.moment").firstMatch
        tap(record, in: app)
        XCTAssertTrue(savedTag.waitForExistence(timeout: 10))
        let expanded = try resizeIPadWindow(app, targetWidth: wide.width * 0.75, name: "journal-detail-expanded")
        XCTAssertGreaterThanOrEqual(expanded.width - narrowed.width, 48)
        XCTAssertTrue(savedTag.exists)
        goBack(app)
        XCTAssertTrue(app.buttons["review.clearMood"].waitForExistence(timeout: 10))
        XCTAssertTrue(record.exists)
        reveal(record, in: app)
        capture("Pad-journal-08-expanded-day", app, stableSurface: record)
    }

    private func enableIPadWindowedApps(scrollSidebar: Bool = false) -> Bool {
        XCTAssertEqual(UIDevice.current.userInterfaceIdiom, .pad)
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        let multitasking = settings.staticTexts["Multitasking & Gestures"].firstMatch
        if scrollSidebar {
            let sidebar = settings.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.69))
            for _ in 0..<6 where !multitasking.isHittable {
                sidebar.press(forDuration: 0.05, thenDragTo: sidebar.withOffset(CGVector(dx: 0, dy: -242)),
                              withVelocity: .slow, thenHoldForDuration: 0.15)
            }
        }
        if !multitasking.isHittable {
            let sidebar = settings.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.33))
            sidebar.press(forDuration: 0.05, thenDragTo: sidebar.withOffset(CGVector(dx: 0, dy: 260)))
            let search = settings.searchFields.firstMatch
            guard search.waitForExistence(timeout: 8), search.isHittable else {
                captureFailure("Window-resize-settings-unavailable", settings)
                XCTFail("Could not reach system Settings search for Multitasking & Gestures.")
                return false
            }
            search.tap()
            search.typeText("Multitasking")
        }
        guard multitasking.waitForExistence(timeout: 8), multitasking.isHittable else {
            captureFailure("Window-resize-multitasking-unavailable", settings)
            XCTFail("System multitasking settings are unavailable.")
            return false
        }
        multitasking.tap()
        let windowed = settings.staticTexts["Windowed Apps"].firstMatch
        guard windowed.waitForExistence(timeout: 8), windowed.isHittable else {
            captureFailure("Windowed-apps-unavailable", settings)
            XCTFail("Could not turn on the public system Windowed Apps mode.")
            return false
        }
        windowed.tap()
        return true
    }

    private func resizeIPadWindow(_ app: XCUIApplication, targetWidth: CGFloat, name: String,
                                  targetHeight: CGFloat? = nil, keyboard: XCUIElement? = nil) throws -> CGRect {
        let window = app.windows.firstMatch
        let before = window.frame
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let handle = springboard.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@", "Resize Private Moments")
        ).firstMatch
        let source: XCUICoordinate
        if let keyboard, keyboard.isHittable,
           !handle.exists || !handle.isHittable || handle.frame.intersects(keyboard.frame) {
            // iPadOS also supports resizing from the top-right corner when
            // the software keyboard covers the usual bottom-right handle.
            source = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0))
                .withOffset(CGVector(dx: -3, dy: 3))
            print("Resizing \(name) from the uncovered top-right corner.")
        } else {
            guard handle.waitForExistence(timeout: 8), handle.isHittable else {
                captureFailure("Window-resize-handle-unavailable-\(name)", springboard)
                throw NSError(domain: "PrivateMoments.WindowVerification", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: "System window handle could not receive a drag."])
            }
            source = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        }
        let delta = targetWidth - before.width
        let verticalDelta = (targetHeight ?? before.height) - before.height
        // In this simulator's Windowed Apps mode the window resizes about its
        // center: the right edge moves the drag distance, and the left mirrors it.
        source.press(forDuration: 0.10, thenDragTo: source.withOffset(CGVector(dx: delta / 2, dy: verticalDelta / 2)),
                     withVelocity: .slow, thenHoldForDuration: 0.10)
        let resized = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            window.exists && (window.frame.width - before.width) * (delta > 0 ? 1 : -1) >= 48
        }, object: nil)
        guard XCTWaiter.wait(for: [resized], timeout: 10) == .completed else {
            captureFailure("Window-resize-no-geometry-change-\(name)", app)
            throw NSError(domain: "PrivateMoments.WindowVerification", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "Window width did not change from \(before) toward \(targetWidth)."])
        }
        waitForStableFrame(window, message: "The resized system window must settle.")
        print("System window resize \(name): \(before) → \(window.frame).")
        captureSystem("Window-resize-\(name)", app)
        return window.frame
    }

    private func createRotatingDraft(language: String, app: XCUIApplication) {
        tap(app.buttons["today.addRecord"], in: app)
        replaceNumber(app.textFields["recap.minutes"], with: "3", in: app)
        dismissRecapKeyboard(language: language, app: app)
        replaceNumber(app.textFields["recap.seconds"], with: "8", in: app)
        dismissRecapKeyboard(language: language, app: app)
        let note = app.textViews["recap.note"]
        tap(note, in: app)
        note.typeText(rotationNote)
        dismissRecapKeyboard(language: language, app: app)
        rotateInterface(.landscapeLeft, stage: "draft", language: language, app: app)
        assertRotationDraft(app)
        revealFully(from: note, through: note, in: app)
        capture("Rotation-draft-landscape-\(language)", app)
        tap(app.buttons["recap.cancel"], in: app)
        let keep = language == "en" ? "Edit" : "继续编辑"
        let discard = language == "en" ? "Discard" : "放弃"
        captureVisibleConfirmation("Rotation-discard-confirm-\(language)", keep: keep, discard: discard, app: app)
        cancelConfirmation(keep, destructiveAction: discard, in: app)
        rotateInterface(.portrait, stage: "retained-draft", language: language, app: app)
        assertRotationDraft(app)
        revealFully(from: note, through: note, in: app)
        capture("Rotation-draft-portrait-\(language)", app)
        tap(app.buttons["recap.saveToolbar"], in: app)
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
    }

    private func assertRotationDraft(_ app: XCUIApplication) {
        XCTAssertEqual(app.textFields["recap.minutes"].value as? String, "3")
        XCTAssertEqual(app.textFields["recap.seconds"].value as? String, "8")
        XCTAssertEqual(app.textViews["recap.note"].value as? String, rotationNote)
        let save = app.buttons["recap.saveToolbar"]
        XCTAssertTrue(save.isEnabled && save.isHittable)
        print("Draft save target: \(save.frame.size) in window \(app.windows.firstMatch.frame.size).")
        assertToolbarTarget(save)
    }

    private func inspectRotatingNavigation(language: String, app: XCUIApplication) {
        rotateInterface(.landscapeLeft, stage: "today", language: language, app: app)
        for action in [app.buttons["today.startMoment"], app.buttons["today.addRecord"]] {
            XCTAssertTrue(action.isHittable && app.windows.firstMatch.frame.contains(action.frame))
        }
        capture("Rotation-today-landscape-\(language)", app)
        selectTab("Timeline", "时间线", language: language, app: app)
        let row = app.buttons.matching(identifier: "moment.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, language == "en" ? "1 moment" : "1 条记录")
        capture("Rotation-timeline-landscape-\(language)", app)
        tap(row, in: app)
        rotateInterface(.landscapeRight, stage: "detail", language: language, app: app)
        revealFully(from: app.staticTexts["detail.note"], through: app.staticTexts["detail.note"], in: app)
        XCTAssertEqual(app.staticTexts["detail.note"].label, rotationNote)
        capture("Rotation-detail-landscape-\(language)", app)
        tap(app.buttons["detail.editToolbar"], in: app)
        assertRotationDraft(app)
        tap(app.buttons["recap.cancel"], in: app)
        XCTAssertTrue(app.buttons["detail.editToolbar"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.alerts.firstMatch.exists, "Unchanged editing should return directly to the same detail.")
        rotateInterface(.portrait, stage: "detail-return", language: language, app: app)
        revealFully(from: app.staticTexts["detail.note"], through: app.staticTexts["detail.note"], in: app)
        XCTAssertEqual(app.staticTexts["detail.note"].label, rotationNote)
        capture("Rotation-detail-portrait-\(language)", app)
        returnFromRotatingDetail(app)
        selectTab("Settings", "设置", language: language, app: app)
        rotateInterface(.landscapeLeft, stage: "settings", language: language, app: app)
        revealFully(from: app.staticTexts["settings.savedCountTitle"], through: app.staticTexts["settings.savedCount"], in: app)
        XCTAssertEqual(app.staticTexts["settings.savedCount"].label, "1")
        capture("Rotation-settings-landscape-\(language)", app)
        selectTab("Today", "今天", language: language, app: app)
    }

    private func returnFromRotatingDetail(_ app: XCUIApplication) {
        // The first navigation button may belong to a transitioning stack.
        // Resolve the native back control and prove the destination after one tap.
        let back = app.navigationBars.buttons.matching(identifier: "BackButton").firstMatch
        guard back.waitForExistence(timeout: 10) else {
            captureFailure("Rotation-back-unavailable", app)
            return XCTFail("The rotated detail must expose its native Back control.")
        }
        waitForStableFrame(back, requireHittable: true, message: "Rotated Back control must settle.")
        print("Rotated native Back before tap: \(back.debugDescription)")
        back.tap()
        let returned = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.staticTexts["timeline.resultCount"].exists &&
                !app.buttons["detail.editToolbar"].exists
        }, object: nil)
        guard XCTWaiter.wait(for: [returned], timeout: 15) == .completed else {
            captureFailure("Rotation-back-destination-unavailable", app)
            return XCTFail("One native Back tap must return to Timeline after rotation.")
        }
    }

    private func inspectRotatingPausedTimer(language: String, app: XCUIApplication) {
        tap(app.buttons["today.startMoment"], in: app)
        let pause = app.buttons["session.pauseResume"]
        tap(pause, in: app)
        XCTAssertEqual(pause.label, language == "en" ? "Resume" : "继续")
        rotateInterface(.portrait, stage: "paused-timer", language: language, app: app)
        XCTAssertEqual(pause.label, language == "en" ? "Resume" : "继续")
        reveal(app.buttons["session.finish"], in: app)
        capture("Rotation-timer-portrait-\(language)", app)
        tap(app.buttons["session.cancel"], in: app)
        tap(app.buttons[language == "en" ? "Discard" : "放弃"], in: app)
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
    }

    private func assertRotationRecordAfterRelaunch(language: String, app: XCUIApplication) {
        app.terminate()
        app.launch()
        rotateInterface(.portrait, stage: "relaunch", language: language, app: app)
        selectTab("Timeline", "时间线", language: language, app: app)
        let row = app.buttons.matching(identifier: "moment.row").firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, language == "en" ? "1 moment" : "1 条记录")
        tap(row, in: app)
        revealFully(from: app.staticTexts["detail.note"], through: app.staticTexts["detail.note"], in: app)
        XCTAssertEqual(app.staticTexts["detail.note"].label, rotationNote)
        capture("Rotation-relaunched-portrait-\(language)", app)
        tap(app.buttons["detail.editToolbar"], in: app)
        assertRotationDraft(app)
    }

    private func rotateInterface(_ orientation: UIDeviceOrientation, stage: String, language: String, app: XCUIApplication,
                                 retryUnappliedRotation: Bool = false) {
        let previousOrientation = XCUIDevice.shared.orientation
        let window = app.windows.firstMatch
        let hasExpectedGeometry = NSPredicate { _, _ in
            guard window.exists else { return false }
            let frame = window.frame
            return frame.width > 0 && frame.height > 0 &&
                (orientation.isLandscape ? frame.width > frame.height : frame.height > frame.width)
        }
        func waitForRotation() -> Bool {
            let changed = XCTNSPredicateExpectation(predicate: hasExpectedGeometry, object: nil)
            return XCTWaiter.wait(for: [changed], timeout: 20) == .completed
        }
        XCUIDevice.shared.orientation = orientation
        var rotated = waitForRotation()
        if retryUnappliedRotation && !rotated && previousOrientation != orientation &&
            XCUIDevice.shared.orientation == orientation {
            print("Device orientation changed without a matching app frame at \(stage). Reissuing the system rotation once.")
            captureFailure("Rotation-retry-before-\(stage)-\(language)", app)
            if orientation.isLandscape {
                XCUIDevice.shared.orientation = orientation == .landscapeLeft ? .landscapeRight : .landscapeLeft
            } else {
                XCUIDevice.shared.orientation = previousOrientation
                waitForStableFrame(window, message: "The window must settle before the second rotation event.")
                XCUIDevice.shared.orientation = orientation
            }
            rotated = waitForRotation()
        }
        guard rotated else {
            let observed = XCUIDevice.shared.orientation
            let frame = window.frame
            print("Rotation failure state. Locale: \(language); stage: \(stage); requested: \(orientation.rawValue); observed device: \(observed.rawValue); app state: \(app.state.rawValue); window: \(frame).")
            if stage == "journal-rotation-readiness", observed.isLandscape, frame.height > frame.width,
               app.state == .runningForeground {
                let display = XCUIScreen.main.screenshot().image.size
                if display.height > display.width {
                    // The display stayed in portrait before either keyboard field was opened.
                    print("PM_SIMULATOR_ROTATION_PREFLIGHT_DID_NOT_ROTATE")
                }
            }
            captureFailure("Rotation-interface-unavailable-\(stage)-\(language)", app)
            captureFailure("Rotation-system-after-unavailable-\(stage)-\(language)", XCUIApplication(bundleIdentifier: "com.apple.springboard"))
            return XCTFail("The actual app interface must rotate, not only the device orientation value.")
        }
        waitForStableFrame(window, message: "The rotated application window must settle.")
        print("Verified rotated app geometry. Locale: \(language); stage: \(stage); device: \(orientation.rawValue); frame: \(window.frame).")
    }

    func testBackupFileRoundTrip() throws {
        runBackupFileRoundTrip(language: "en")
    }

    func testChineseBackupFileRoundTrip() throws {
        runBackupFileRoundTrip(language: "zh-Hans")
    }

    private func runBackupFileRoundTrip(language: String) {
        let english = language == "en"
        let app = makeApp(language: language)
        app.launch()
        tap(app.buttons["today.addRecord"], in: app)
        replaceNumber(app.textFields["recap.minutes"], with: "4", in: app)
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        replaceNumber(app.textFields["recap.seconds"], with: "7", in: app)
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        tap(app.textViews["recap.note"], in: app)
        app.textViews["recap.note"].typeText("Synthetic backup note")
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        tap(app.buttons["recap.saveToolbar"], in: app)
        selectTab("Settings", "设置", language: language, app: app)
        tap(app.buttons["settings.export"], in: app)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        assertExportWarning(app.alerts.firstMatch, language: language, app: app)
        tap(app.alerts.firstMatch.buttons[english ? "Export" : "导出"], in: app)
        // The fresh hosted Simulator can take over 45 seconds to launch the
        // DocumentManager extension. Wait for actual controls, not a fixed nap
        // or a blank sheet that merely finished its presentation animation.
        let browserDeadline = Date().addingTimeInterval(90)
        let browserReady = waitForLocalExportBrowser(app, timeout: max(0, browserDeadline.timeIntervalSinceNow))
        guard browserReady else {
            captureFailure("Exporter-browser-unavailable-\(language)", app)
            return XCTFail("The system exporter must show the local browser or a real location control.")
        }
        // Each locale exports one distinct default filename on the fresh host.
        // iOS may hide Save As on first presentation; use the real default name.
        let filename = english ? "Private-Moments-Backup" : "私密时刻-备份"
        saveToLocalFiles(app, language: language, browserDeadline: browserDeadline)
        let saved = app.staticTexts[english ? "Backup saved." : "备份已保存。"]
        XCTAssertTrue(saved.waitForExistence(timeout: 15), "Only the real exporter completion may report success.")
        assertBackupResultVisible(saved, in: app)
        capture("Backup-exported-\(language)", app)
        let dismissFeedback = app.buttons["settings.dismissBackupStatus"]
        XCTAssertEqual(dismissFeedback.label, english ? "Dismiss message" : "关闭提示")
        assertToolbarTarget(dismissFeedback)
        waitForStableFrame(dismissFeedback, requireHittable: true,
            message: "Backup feedback dismissal must settle before one tap.")
        dismissFeedback.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            !app.staticTexts["settings.backupStatus"].exists
        }, object: nil)
        guard XCTWaiter.wait(for: [dismissed], timeout: 15) == .completed else {
            captureFailure("Backup-dismiss-unavailable-\(language)", app)
            return XCTFail("One feedback dismissal must remove the status without changing journal records.")
        }
        XCTAssertEqual(app.staticTexts["settings.savedCount"].label, "1")

        tapBackupRestore(in: app)
        var cancel: XCUIElement?
        var outside: XCUICoordinate?
        let pickerReady = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            cancel = self.nativeControl(["Cancel", "取消"], app: app, timeout: 0, enabledAction: true)
            outside = self.pickerDismissalPoint(in: app, requireBlank: false)
            return cancel != nil || outside != nil
        }, object: nil)
        // The remote Files scene may hand focus to the app after the sheet first
        // appears. Keep the existing provider-startup budget used for file browsing.
        let pickerResult = XCTWaiter.wait(for: [pickerReady], timeout: 90)
        captureSystem("Import-files-\(language)", app)
        guard pickerResult == .completed else {
            return XCTFail("The system picker has no native cancel action or safe outside dismissal.")
        }
        if let outside {
            // Exercise the real adaptive presentation's escape path on iPad.
            print("Explicit native picker backdrop cancellation; journal checked unchanged afterward.")
            outside.tap()
        } else if let cancel {
            cancel.tap()
        } else {
            return XCTFail("The system picker has no native cancel action or safe outside dismissal.")
        }
        assertImportCancelled(language: language, in: app)
        capture("Import-cancelled-\(language)", app)
        assertBackupFeedbackScrollsAway(language: language, app: app)
        // Keep this notice open to verify that Delete all clears it. The
        // Settings gallery separately checks the visible count's geometry.
        XCTAssertEqual(app.staticTexts["settings.savedCount"].label, "1")
        let delete = app.buttons["settings.deleteAll"]
        revealFully(from: delete, through: delete, in: app)
        XCTAssertGreaterThanOrEqual(delete.frame.height, 44, "Delete needs a full-height touch target.")
        // Tap within the padded row, above the label. Only the confirmation
        // should open; the separate confirmation below still performs deletion.
        delete.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .withOffset(CGVector(dx: 0, dy: 8)).tap()
        let confirmDelete = app.buttons[english ? "Delete all moments" : "删除所有记录"]
        guard confirmDelete.waitForExistence(timeout: 10), confirmDelete.isHittable else {
            captureFailure("Delete-confirmation-unavailable", app)
            return XCTFail("The actual deletion confirmation must appear before confirming.")
        }
        confirmDelete.tap()
        assertDeletedJournal(language: language, in: app)
        assertSavedCount("0", app: app)

        openBackup(filename, language: language, app: app)
        XCTAssertTrue(app.navigationBars[english ? "Review backup" : "确认备份内容"].exists)
        XCTAssertEqual(app.buttons["backup.merge"].label, english ? "Merge backup" : "合并备份")
        capture("Backup-review-\(language)", app)
        assertMetric("backup.newCount", value: "1", app: app)
        assertMetric("backup.updatedCount", value: "0", app: app)
        assertMetric("backup.noteCount", value: "1", app: app)
        revealFully(from: app.buttons["backup.replace"], through: app.buttons["backup.replace"], in: app)
        capture("Backup-review-controls-\(language)", app)
        XCTAssertTrue(app.buttons["backup.merge"].isHittable)
        tap(app.buttons["backup.cancel"], in: app)
        assertSavedCount("0", app: app)
        openBackup(filename, language: language, app: app)
        tap(app.buttons["backup.merge"], in: app)
        assertSavedCount("1", app: app)

        selectTab("Today", "今天", language: language, app: app)
        tap(app.buttons["today.addRecord"], in: app)
        tap(app.buttons["recap.saveToolbar"], in: app)
        selectTab("Settings", "设置", language: language, app: app)
        assertSavedCount("2", app: app)
        openBackup(filename, language: language, app: app)
        assertMetric("backup.updatedCount", value: "1", app: app)
        assertMetric("backup.otherCount", value: "1", app: app)
        capture("Replace-review-\(language)", app)
        tap(app.buttons["backup.replace"], in: app)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        capture("Backup-replace-\(language)", app)
        tap(app.alerts.firstMatch.buttons[english ? "Cancel" : "取消"], in: app)
        tap(app.buttons["backup.cancel"], in: app)
        assertSavedCount("2", app: app)
        openBackup(filename, language: language, app: app)
        tap(app.buttons["backup.replace"], in: app)
        tap(app.alerts.firstMatch.buttons[english ? "Replace" : "替换"], in: app)
        let restored = app.staticTexts[english ? "Local journal replaced from backup." : "已从备份替换本地记录。"]
        XCTAssertTrue(restored.waitForExistence(timeout: 15))
        assertBackupResultVisible(restored, in: app)
        capture("Backup-restored-\(language)", app)
        assertSavedCount("1", app: app)
        app.terminate()
        app.launch()
        selectTab("Timeline", "时间线", language: language, app: app)
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        reveal(app.staticTexts["detail.note"], in: app)
        XCTAssertEqual(app.staticTexts["detail.note"].label, "Synthetic backup note")
        tap(app.buttons["detail.editToolbar"], in: app)
        XCTAssertEqual(app.textFields["recap.minutes"].value as? String, "4")
        XCTAssertEqual(app.textFields["recap.seconds"].value as? String, "7")
        print("Verified real backup file roundtrip and relaunch. Locale: \(language); filename: \(filename); explicit recoveries: \(importRecoveryCount).")
    }

    private func assertDeletedJournal(language: String = "en", in app: XCUIApplication) {
        // Observe the real operation's published outcome before a helper is
        // allowed to dismiss any feedback. No further UI action is performed.
        let published = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.staticTexts[language == "en" ? "Local entries deleted." : "本地记录已删除。"].exists
                && app.staticTexts["settings.savedCount"].label == "0"
                && !app.staticTexts[language == "en" ? "Import cancelled. Records unchanged." : "已取消导入，记录未改动。"].exists
        }, object: nil)
        let result = XCTWaiter.wait(for: [published], timeout: 15)
        if result != .completed { captureFailure("Delete-all-outcome-unavailable", app) }
        XCTAssertEqual(result, .completed,
            "Deletion must publish success, zero records and clear the previous cancellation notice.")
    }

    private func assertSavedCount(_ value: String, app: XCUIApplication) {
        let dismiss = app.buttons["settings.dismissBackupStatus"]
        if dismiss.exists {
            // Read the captured result, then explicitly close it before
            // inspecting the journal. This is a user action, not a store reset.
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                dismiss.exists && dismiss.isHittable
            }, object: nil)
            guard XCTWaiter.wait(for: [ready], timeout: 15) == .completed else {
                captureFailure("Backup-feedback-dismiss-unavailable", app)
                return XCTFail("Backup feedback did not become actionable after review dismissal.")
            }
            dismiss.tap()
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                !app.staticTexts["settings.backupStatus"].exists
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 5), .completed)
        }
        let count = app.staticTexts["settings.savedCount"]
        reveal(count, in: app)
        XCTAssertEqual(count.label, value)
    }

    private func assertImportCancelled(language: String = "en", in app: XCUIApplication) {
        let notice = app.staticTexts[language == "en" ? "Import cancelled. Records unchanged." : "已取消导入，记录未改动。"]
        let exists = notice.waitForExistence(timeout: 15)
        if !exists { captureFailure("Import-cancelled-unavailable-\(language)", app) }
        XCTAssertTrue(exists)
        assertBackupResultVisible(notice, in: app)
    }

    private func assertBackupFeedbackScrollsAway(language: String, app: XCUIApplication) {
        let scroll = app.scrollViews["settings.scroll"]
        let notice = app.staticTexts["settings.backupStatus"]
        XCTAssertTrue(scroll.exists)
        XCTAssertTrue(scroll.descendants(matching: .staticText).matching(identifier: "settings.backupStatus").firstMatch.exists,
            "The complete result must belong to scroll content, not a fixed block outside it.")
        let viewport = scroll.frame.intersection(app.windows.firstMatch.frame)
        XCTAssertGreaterThan(viewport.height, app.windows.firstMatch.frame.height * 0.65,
            "A long result must not reserve almost half the screen above the scroll viewport.")
        if backupActionsFitWithFeedback(language: language, app: app) { return }
        var drags = 0
        while drags < 3 && notice.frame.maxY > viewport.minY {
            scroll.swipeUp()
            drags += 1
        }
        XCTAssertLessThanOrEqual(notice.frame.maxY, viewport.minY,
            "Normal scrolling must move the retained result out of the content viewport.")
        XCTAssertTrue(notice.exists, "Scrolling must not dismiss or truncate the feedback.")
        XCTAssertEqual(app.staticTexts["settings.savedCount"].label, "1")
        capture("Import-feedback-scrolled-\(language)", app)
        print("Verified scrollable backup feedback. Locale: \(language); viewport: \(viewport); drags: \(drags); notice: \(notice.frame).")
    }

    private func backupActionsFitWithFeedback(language: String, app: XCUIApplication) -> Bool {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return false }
        let window = app.windows.firstMatch.frame
        let navigation = app.navigationBars.firstMatch
        let tab = app.tabBars.firstMatch
        let top = navigation.exists ? navigation.frame.maxY : window.minY
        let bottom = tab.exists && tab.frame.midY > window.midY ? tab.frame.minY : window.maxY
        let bounds = CGRect(x: window.minX, y: top, width: window.width, height: bottom - top)
        let actions = [app.buttons["settings.export"], app.buttons["settings.restore"], app.buttons["settings.deleteAll"]]
        let frames = actions.map(\.frame)
        guard zip(actions, frames).allSatisfy({ action, frame in
            action.exists && action.isHittable && !frame.isEmpty && bounds.contains(frame)
        }) else { return false }
        let notice = app.staticTexts["settings.backupStatus"]
        XCTAssertTrue(bounds.contains(notice.frame), "The complete retained message must also fit.")
        XCTAssertTrue(frames.allSatisfy { $0.minY >= notice.frame.maxY },
            "All backup and deletion actions must remain below the complete message.")
        XCTAssertEqual(app.staticTexts["settings.savedCount"].label, "1")
        capture("Import-feedback-all-actions-\(language)", app)
        print("Verified backup actions fit with retained feedback. Locale: \(language); viewport: \(bounds); export: \(frames[0]); restore: \(frames[1]); delete: \(frames[2]); notice: \(notice.frame).")
        return true
    }

    private func assertAboveBottomTabBar(_ element: XCUIElement, message: String, app: XCUIApplication,
                                         file: StaticString = #filePath, line: UInt = #line) {
        let window = app.windows.firstMatch.frame
        let tabBar = app.tabBars.firstMatch
        let bottom = tabBar.exists && tabBar.frame.midY > window.midY ? tabBar.frame.minY : window.maxY
        let frame = element.frame
        XCTAssertTrue(element.exists && !frame.isEmpty && window.contains(frame) && frame.maxY <= bottom,
                      "\(message) Element: \(frame); unobstructed bottom: \(bottom).", file: file, line: line)
    }

    private func assertValueLayout(title: XCUIElement, value: XCUIElement, stacked: Bool) {
        XCTAssertTrue(title.exists)
        XCTAssertTrue(value.exists)
        if stacked {
            XCTAssertGreaterThanOrEqual(value.frame.minY, title.frame.maxY,
                "Accessibility sizes must put the value below its complete title.")
        } else {
            XCTAssertGreaterThanOrEqual(value.frame.minX, title.frame.maxX,
                "Standard sizes retain a trailing value.")
        }
    }

    private func assertExportWarning(_ warning: XCUIElement, language: String, app: XCUIApplication) {
        let message = warning.staticTexts[language == "en" ? "Includes private notes." : "包含私密备注。"]
        let export = warning.buttons[language == "en" ? "Export" : "导出"]
        let cancel = warning.buttons[language == "en" ? "Cancel" : "取消"]
        XCTAssertTrue(message.exists)
        for element in [message, export, cancel] {
            XCTAssertTrue(element.isHittable, "The complete warning must be readable without scrolling.")
            XCTAssertGreaterThan(element.frame.width, 0)
            XCTAssertGreaterThan(element.frame.height, 0)
            XCTAssertGreaterThanOrEqual(element.frame.minX, max(app.windows.firstMatch.frame.minX, warning.frame.minX))
            XCTAssertLessThanOrEqual(element.frame.maxX, min(app.windows.firstMatch.frame.maxX, warning.frame.maxX))
            XCTAssertGreaterThanOrEqual(element.frame.minY, max(app.windows.firstMatch.frame.minY, warning.frame.minY))
            XCTAssertLessThanOrEqual(element.frame.maxY, min(app.windows.firstMatch.frame.maxY, warning.frame.maxY))
        }
        XCTAssertLessThanOrEqual(message.frame.maxY, min(export.frame.minY, cancel.frame.minY),
            "The warning text must finish above the actions, including at the largest text size.")
        assertToolbarTarget(export)
        assertToolbarTarget(cancel)
    }

    private func assertBackupResultVisible(_ result: XCUIElement, in app: XCUIApplication) {
        // No reveal/swipe is allowed here: the actual completion must bring
        // its feedback into view, rather than the test doing that work.
        // Callers already wait up to 15 seconds for the actual result message.
        // Read geometry once, not inside a timed predicate: synchronous remote
        // attribute reads can exhaust its clock even when every condition is true.
        // Their duration is not a measurement of the app's response time.
        let window = app.windows.containing(.staticText, identifier: "settings.backupStatus").firstMatch
        guard window.exists else {
            captureFailure("Backup-result-unavailable", app)
            return XCTFail("No application window contains the feedback.")
        }
        let viewport = window.frame
        let frame = window.staticTexts["settings.backupStatus"].frame
        // Native navigation/tab surfaces can be separate from the content window.
        let navigation = app.navigationBars.firstMatch
        let navigationFrame = navigation.exists ? navigation.frame : nil
        let tabBar = app.tabBars.firstMatch
        let tabFrame = tabBar.exists ? tabBar.frame : nil
        let top = navigationFrame?.maxY ?? viewport.minY
        let bottom = tabFrame.map { $0.midY > viewport.midY ? $0.minY : viewport.maxY }
            ?? viewport.maxY
        let validFrames = !frame.isEmpty && !frame.isInfinite && !frame.isNull
            && !viewport.isEmpty && !viewport.isInfinite && !viewport.isNull
        let fullyVisible = validFrames && frame.minY >= top && frame.maxY <= bottom
            && frame.minX >= viewport.minX && frame.maxX <= viewport.maxX
        let unobscured = result.exists && app.state == .runningForeground
            && !app.alerts.firstMatch.exists && !app.sheets.firstMatch.exists
            && !app.collectionViews["File View"].exists
        if !fullyVisible || !unobscured {
            print("Backup feedback visibility: frame=\(frame), viewport=\(viewport), top=\(top), bottom=\(bottom), unobscured=\(unobscured).")
            captureFailure("Backup-result-unavailable", app)
        }
        XCTAssertTrue(fullyVisible && unobscured,
            "Backup completion feedback must be fully visible without a test scroll.")
    }

    private func assertMetric(_ identifier: String, value: String, app: XCUIApplication) {
        let metric = app.staticTexts[identifier]
        reveal(metric, in: app)
        XCTAssertEqual(metric.label, value)
    }

    private func nativeControl(_ labels: [String], app: XCUIApplication, timeout: TimeInterval = 2,
        surface: XCUIElement? = nil, enabledAction: Bool = false) -> XCUIElement? {
        let scope: XCUIElement = surface ?? app
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            for label in labels {
                let predicate = NSPredicate(format: "label == %@", label)
                let items = scope.buttons.matching(predicate).allElementsBoundByIndex
                    + (enabledAction ? [] : scope.staticTexts.matching(predicate).allElementsBoundByIndex)
                for item in items {
                    if item.exists && item.isHittable && (!enabledAction || item.isEnabled) { return item }
                }
            }
        } while Date() < deadline
        return nil
    }

    private func waitForLocalExportBrowser(_ app: XCUIApplication, timeout: TimeInterval) -> Bool {
        // Let XCTest schedule accessibility polling while the system File
        // Provider starts. A title can report readiness without being a button.
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            self.localFileRoots(in: app).firstMatch.exists || !self.nativeLocalLocations(in: app).isEmpty
        }, object: nil)
        return XCTWaiter.wait(for: [ready], timeout: timeout) == .completed
    }

    private func saveToLocalFiles(_ app: XCUIApplication, language: String, browserDeadline: Date) {
        // A visible location title is not a sidebar action: tapping it can open
        // Browse and turn its unrelated More menu into Edit. Stay in a ready
        // local browser, or navigate using the actual location cell/button.
        guard enterLocalExportBrowser(app, timeout: max(0, browserDeadline.timeIntervalSinceNow)) else {
            captureSystem("Exporter-unavailable", app)
            return XCTFail("The native local destination is not available.")
        }
        let root = localFileRoots(in: app).firstMatch
        // Sidebar appearance does not establish completed provider navigation.
        // Share the original 90-second browser budget across both phases;
        // never reset that budget after tapping the native location once.
        let remaining = max(0, browserDeadline.timeIntervalSinceNow)
        print("Waiting for actual local export root within remaining browser budget: \(remaining) seconds.")
        guard root.waitForExistence(timeout: remaining) else {
            captureSystem("Exporter-unavailable", app)
            return XCTFail("The local file browser did not finish navigating.")
        }
        let labels = ["Save", "Export", "Move", "存储", "保存", "导出", "移动"]
        if let action = nativeControl(labels, app: app, timeout: 15, surface: root, enabledAction: true) {
            captureReadyExporter(action: action, language: language, app: app)
            action.tap()
            return
        }
        if let more = nativeControl(["More", "更多"], app: app, timeout: 5, surface: root, enabledAction: true) { more.tap() }
        guard let folder = nativeControl(["New Folder", "新建文件夹"], app: app, timeout: 5, enabledAction: true) else {
            captureSystem("Exporter-unavailable", app)
            return XCTFail("No writable local folder or New Folder action in system exporter.")
        }
        folder.tap()
        let name = app.alerts.firstMatch.exists ? app.alerts.firstMatch.textFields.firstMatch : app.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        replaceNumber(name, with: "PM Tests", in: app)
        guard let create = nativeControl(["Create", "Done", "创建", "完成"], app: app, timeout: 5, enabledAction: true) else { return XCTFail("Missing native folder creation action") }
        create.tap()
        guard let save = nativeControl(labels, app: app, timeout: 15,
            surface: localFileRoots(in: app).firstMatch, enabledAction: true) else { return XCTFail("No enabled system save action") }
        captureReadyExporter(action: save, language: language, app: app)
        save.tap()
    }

    private func enterLocalExportBrowser(_ app: XCUIApplication, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        let root = localFileRoots(in: app).firstMatch
        let window = app.windows.firstMatch
        var previousLocationFrame: CGRect?
        repeat {
            if root.exists { return true }
            guard let location = nativeLocalLocations(in: app).first(where: {
                $0.exists && $0.isHittable && $0.isEnabled
            }) else {
                previousLocationFrame = nil
                continue
            }
            let frame = location.frame
            let bounds = window.frame
            // Files can navigate to the local root while this temporary
            // sidebar row is being resolved. Confirm it has settled and let a
            // ready provider win before tapping a live screen coordinate.
            if root.exists { return true }
            if frame == previousLocationFrame, !frame.isEmpty, bounds.contains(frame) {
                window.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: frame.midX - bounds.minX, dy: frame.midY - bounds.minY)).tap()
                return true
            }
            previousLocationFrame = frame
        } while Date() < deadline
        return root.exists
    }

    private func captureReadyExporter(action: XCUIElement, language: String, app: XCUIApplication) {
        waitForStableFrame(action, requireHittable: true, message: "The real system save action must settle before capture.")
        XCTAssertTrue(action.isEnabled && action.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(action.frame), "The complete system save action must be on screen.")
        captureSystem("Export-files-\(language)", app)
        print("Verified ready native export action. Locale: \(language); label: \(action.label); frame: \(action.frame).")
    }

    private func tapBackupRestore(in app: XCUIApplication) {
        let restore = app.buttons["settings.restore"]
        revealFully(from: restore, through: restore, in: app)
        waitForStableFrame(restore, requireHittable: true, message: "The visible restore action must settle before tapping.")
        assertAboveBottomTabBar(restore, message: "The restore action must clear the tab bar.", app: app)
        restore.tap()
    }

    private func openBackup(_ filename: String, language: String = "en", app: XCUIApplication) {
        let originalCount = app.staticTexts["settings.savedCount"].label
        tapBackupRestore(in: app)
        for attempt in 0..<2 {
            let selection = selectBackupFile(filename, app: app)
            if app.buttons["backup.merge"].exists { return }
            switch selection {
            case .failed: return
            case .pendingDelivery, .unavailablePicker:
                // An actual selection can remain undelivered, or the native
                // browser can fail to load. Both share one explicit escape and
                // reopen budget; never infer a read or retry the whole test.
                guard attempt == 0 else {
                    captureSystem("Import-selection-unresolved", app)
                    return XCTFail("The system picker has no bounded recovery left.")
                }
                let cancel: () -> Void
                let reason: String
                if case .unavailablePicker(let outside) = selection {
                    cancel = { outside.tap() }
                    reason = "picker-unavailable"
                } else {
                    guard app.collectionViews["File View"].exists,
                          let button = nativeControl(["Cancel", "取消"], app: app) else {
                        captureSystem("Import-selection-unresolved", app)
                        return XCTFail("A pending system selection has no native cancel action.")
                    }
                    cancel = { button.tap() }
                    reason = "picker-not-delivered"
                }
                importRecoveryCount += 1
                captureSystem("Import-recovery-\(importRecoveryCount)-\(language)", app)
                cancel()
                assertImportCancelled(language: language, in: app)
                XCTAssertEqual(app.staticTexts["settings.savedCount"].label, originalCount)
                print("Explicit system backup reselection \(importRecoveryCount); local record count unchanged. Reason: \(reason).")
                tapBackupRestore(in: app)
                continue
            case .delivered: break
            }
            let chooseAgain = app.buttons["settings.chooseBackupAgain"]
            guard attempt == 0, chooseAgain.exists else {
                captureSystem("Import-selection-unresolved", app)
                return XCTFail("The real file selection must reach review after at most one explicit reselection.")
            }
            // A provider can withdraw its temporary URL before capture. Only
            // this typed source error offers recovery; decoder/staging errors
            // still fail. Verify no data write, then use the actual UI again.
            XCTAssertEqual(app.staticTexts["settings.savedCount"].label, originalCount)
            let message = app.descendants(matching: .any).matching(identifier: "settings.backupUnavailableMessage").firstMatch
            revealFully(from: message, through: chooseAgain, in: app)
            importRecoveryCount += 1
            print("Explicit system backup reselection \(importRecoveryCount); local record count unchanged. Reason: source-unavailable.")
            captureSystem("Import-recovery-\(importRecoveryCount)-\(language)", app)
            tap(chooseAgain, in: app)
        }
        XCTFail("Backup review did not open after the explicit recovery action.")
    }

    private func localFileRoots(in app: XCUIApplication) -> XCUIElementQuery {
        app.otherElements.matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "DOC.browsingRoot Source: com.apple.FileProvider.LocalStorage,"
        ))
    }

    private func selectBackupFile(_ filename: String, app: XCUIApplication) -> BackupSelectionResult {
        // The native Files service is a separate process. Wait for its actual
        // browser, as the exporter already does, before looking for a filename.
        guard app.collectionViews["File View"].waitForExistence(timeout: 90) else {
            if let outside = pickerDismissalPoint(in: app, requireBlank: true) {
                return .unavailablePicker(outside)
            }
            captureSystem("Import-file-unavailable", app)
            XCTFail("The native browser is unavailable and has no safe blank-panel dismissal.")
            return .failed
        }
        let predicate = NSPredicate(format: "label CONTAINS[cd] %@", filename)
        func selectedFile() -> XCUIElement? {
            // Browse can reopen its previous local folder directly. Scope the
            // file to the actual local provider, never a Recents staging copy.
            let localRoots = localFileRoots(in: app)
            for root in localRoots.allElementsBoundByIndex {
                for browser in root.collectionViews.matching(identifier: "File View").allElementsBoundByIndex {
                    for item in browser.cells.matching(predicate).allElementsBoundByIndex {
                        if item.exists && item.isHittable { return item }
                    }
                }
            }
            return nil
        }
        var file: XCUIElement?
        for _ in 0..<3 {
            let navigationDeadline = Date().addingTimeInterval(3)
            repeat { file = selectedFile() } while file == nil && Date() < navigationDeadline
            if file != nil { break }
            if let location = localFilesLocation(app, timeout: 1) { location.tap() }
            else if let browse = nativeControl(["Browse", "浏览"], app: app, timeout: 3) { browse.tap() }
        }
        let deadline = Date().addingTimeInterval(10)
        while file == nil && Date() < deadline { file = selectedFile() }
        guard let file else {
            captureSystem("Import-file-unavailable", app)
            XCTFail("Exported file is not available in the real document picker.")
            return .failed
        }
        waitForStableFrame(file, requireHittable: true, message: "The system file cell must finish presenting.")
        XCTAssertTrue(file.isEnabled, "The exported JSON must be selectable in the real picker.")
        let thumbnail = file.images.firstMatch
        if thumbnail.exists && !thumbnail.frame.isEmpty {
            // Icon-mode cells include a filename/metadata area below the
            // actual document thumbnail; choose the visible document itself.
            let target = thumbnail.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            XCTAssertTrue(file.frame.contains(target.screenPoint))
            XCTAssertTrue(app.windows.firstMatch.frame.contains(target.screenPoint))
            target.tap()
        } else {
            file.tap()
        }
        if !app.buttons["backup.merge"].waitForExistence(timeout: 5),
           !app.buttons["settings.chooseBackupAgain"].exists,
           let open = nativeControl(["Open", "打开"], app: app) { open.tap() }
        let resolved = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.buttons["backup.merge"].exists || app.buttons["settings.chooseBackupAgain"].exists
        }, object: nil)
        return XCTWaiter.wait(for: [resolved], timeout: 30) == .completed ? .delivered : .pendingDelivery
    }

    private func pickerDismissalPoint(in app: XCUIApplication, requireBlank: Bool) -> XCUICoordinate? {
        let window = app.windows.firstMatch
        let viewport = window.frame
        guard !viewport.isEmpty, !viewport.isNull, !viewport.isInfinite else { return nil }
        // Match the actual adaptive presentation backdrop and its sibling panel,
        // not a guessed sheet size or a tap on an underlying journal control.
        for overlay in window.children(matching: .other).allElementsBoundByIndex.reversed() {
            let children = overlay.children(matching: .other)
            let backdrop = children.matching(identifier: "PopoverDismissRegion").firstMatch
            guard backdrop.exists else { continue }
            for panel in children.allElementsBoundByIndex where panel.identifier != "PopoverDismissRegion" {
                let frame = panel.frame
                guard !frame.isEmpty, frame != viewport, viewport.contains(frame) else { continue }
                if requireBlank {
                    guard panel.buttons.count == 0, panel.staticTexts.count == 0,
                          panel.collectionViews.count == 0 else { continue }
                }
                for offset in [CGVector(dx: 0.05, dy: 0.5), CGVector(dx: 0.95, dy: 0.5)] {
                    let point = window.coordinate(withNormalizedOffset: offset)
                    if viewport.contains(point.screenPoint), backdrop.frame.contains(point.screenPoint),
                       !frame.insetBy(dx: -8, dy: -8).contains(point.screenPoint) { return point }
                }
            }
        }
        return nil
    }

    private func nativeLocalLocations(in app: XCUIApplication) -> [XCUIElement] {
        let predicate = NSPredicate(format: "label IN %@", ["On My iPhone", "On My iPad", "我的 iPhone", "我的 iPad"])
        return app.buttons.matching(predicate).allElementsBoundByIndex
            + app.cells.matching(predicate).allElementsBoundByIndex
    }

    private func localFilesLocation(_ app: XCUIApplication, timeout: TimeInterval) -> XCUIElement? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            for location in nativeLocalLocations(in: app) {
                if location.exists && location.isHittable && location.isEnabled { return location }
            }
        } while Date() < deadline
        return nil
    }

    private func captureSystem(_ name: String, _ app: XCUIApplication) {
        capture(name, app, stableSurface: app.windows.firstMatch)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = name + "-hierarchy"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
    }

    private func captureFailure(_ name: String, _ app: XCUIApplication) {
        // Capture the physical simulator surface first, even when a failing
        // app cannot provide a stable window or accessibility snapshot.
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = name + "-hierarchy"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
    }

    func testTerminationPreservesOnlyExplicitlySavedRecords() throws {
        let app = makeApp()
        app.launch()
        let start = app.buttons["today.startMoment"]
        let add = app.buttons["today.addRecord"]
        tap(start, in: app)
        tap(app.buttons["session.finish"], in: app)
        let note = app.textViews["recap.note"]
        tap(note, in: app)
        note.typeText("Explicitly saved synthetic note")
        dismissRecapKeyboard(language: "en", app: app)
        tap(app.buttons["recap.saveToolbar"], in: app)

        tap(add, in: app)
        tap(note, in: app)
        note.typeText("Unsaved synthetic draft")
        XCTAssertEqual(note.value as? String, "Unsaved synthetic draft")
        app.terminate()
        app.launch()
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        XCTAssertFalse(note.exists)
        selectTab("Timeline", "时间线", language: "en", app: app)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        XCTAssertEqual(app.staticTexts["detail.note"].label, "Explicitly saved synthetic note")

        goBack(app)
        selectTab("Today", "今天", language: "en", app: app)
        revealFully(from: start, through: start, in: app)
        waitForStableFrame(start, requireHittable: true, message: "The Home timer action is ready to open.")
        start.tap()
        let unfinishedDraft = app.alerts["Unfinished draft"]
        guard unfinishedDraft.waitForExistence(timeout: 10) else {
            captureFailure("Draft-start-conflict-unavailable", app)
            return XCTFail("A new timer must acknowledge the preserved draft first.")
        }
        XCTAssertTrue(unfinishedDraft.buttons["Resume"].exists)
        XCTAssertFalse(app.buttons["session.pauseResume"].exists)
        unfinishedDraft.buttons["Discard"].tap()
        XCTAssertFalse(app.buttons["today.resumeDraft"].exists)
        tap(start, in: app)
        reveal(app.buttons["session.pauseResume"], in: app)
        XCTAssertEqual(app.buttons["session.pauseResume"].label, "Pause")
        app.terminate()
        app.launch()
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["session.pauseResume"].exists)
        selectTab("Timeline", "时间线", language: "en", app: app)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")
    }

    func testSessionAndRecapDiscardConfirmations() throws {
        let app = makeApp()
        app.launch()
        tap(app.buttons["today.startMoment"], in: app)
        tap(app.buttons["session.cancel"], in: app)
        cancelConfirmation("Keep going", destructiveAction: "Discard", in: app)
        XCTAssertTrue(app.buttons["session.finish"].exists)
        XCTAssertEqual(app.buttons["session.pauseResume"].label, "Pause",
            "Keeping a running timer must not silently pause it.")
        tap(app.buttons["session.cancel"], in: app)
        tap(app.buttons["Discard"], in: app)
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)

        tap(app.buttons["today.startMoment"], in: app)
        tap(app.buttons["session.finish"], in: app)
        tap(app.buttons["recap.cancel"], in: app)
        cancelConfirmation("Edit", destructiveAction: "Discard", in: app)
        XCTAssertTrue(app.buttons["recap.save"].exists)
        tap(app.buttons["recap.cancel"], in: app)
        tap(app.buttons["Discard"], in: app)
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
    }

    func testEditingFilteringDeletionAndRelaunch() throws {
        let app = makeApp()
        app.launch()
        tap(app.buttons["today.startMoment"], in: app)
        let pause = app.buttons["session.pauseResume"]
        tap(pause, in: app)
        XCTAssertEqual(pause.label, "Resume")
        tap(pause, in: app)
        XCTAssertEqual(pause.label, "Pause")
        tap(app.buttons["session.finish"], in: app)
        tap(app.buttons["recap.kind.Solo"], in: app)
        let note = app.textViews["recap.note"]
        tap(note, in: app)
        note.typeText("Synthetic private reflection")
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        tap(app.buttons["recap.save"], in: app)
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        tap(app.buttons["detail.edit"], in: app)
        tap(app.buttons["recap.rating.5"], in: app)
        tap(app.buttons["recap.save"], in: app)
        XCTAssertTrue(app.staticTexts["5 of 5"].waitForExistence(timeout: 10))
        tap(app.buttons["detail.edit"], in: app)
        tap(app.buttons["recap.rating.2"], in: app)
        tap(app.buttons["recap.cancel"], in: app)
        tap(app.buttons["Discard"], in: app)
        XCTAssertTrue(app.staticTexts["5 of 5"].waitForExistence(timeout: 10))

        app.terminate()
        app.launch() // Same launch UUID, same persistent test store.
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
        selectTab("Timeline", "时间线", app: app)
        tap(app.segmentedControls.buttons["Together"], in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
        XCTAssertTrue(app.staticTexts["No matching moments"].exists)
        tap(app.buttons["timeline.clearFilters"], in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)
        tap(app.segmentedControls.buttons["Solo"], in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)
        app.windows.firstMatch.swipeDown()
        let search = app.searchFields.firstMatch
        tap(search, in: app)
        let query = "no-matching-mood"
        search.typeText(query)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
        tap(app.buttons["timeline.clearFilters"], in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)
        let keyboardGone = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            !app.keyboards.firstMatch.exists
        }, object: nil)
        let clearResult = XCTWaiter.wait(for: [keyboardGone], timeout: 5)
        if clearResult != .completed { captureFailure("Timeline-clear-keyboard-unavailable", app) }
        XCTAssertEqual(clearResult, .completed)
        XCTAssertFalse(app.keyboards.firstMatch.exists, "Clearing filters should also dismiss search input.")
        tap(search, in: app)
        search.typeText(query)
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: query.count))
        waitForTimelineRows(1, in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)
        search.typeText("Calm")
        waitForTimelineRows(1, in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4))
        // Dismiss search so the keyboard cannot cover the entry row.
        if app.buttons["Cancel"].exists { app.buttons["Cancel"].tap() }
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        XCTAssertTrue(app.staticTexts["5 of 5"].waitForExistence(timeout: 10))
        let savedNote = app.staticTexts["Synthetic private reflection"]
        XCTAssertTrue(savedNote.exists)
        tap(app.buttons["detail.delete"], in: app)
        cancelConfirmation("Cancel", destructiveAction: "Delete moment", in: app)
        XCTAssertTrue(app.buttons["detail.edit"].exists)
        tap(app.buttons["detail.delete"], in: app)
        tap(app.buttons["Delete moment"], in: app)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
    }

    func testManualEntryTimingDateFilterAndPersistence() throws {
        let app = makeApp(failFirstSave: true)
        app.launch()

        func selectOption(_ identifier: String, selected: Bool = true) {
            let option = app.buttons[identifier]
            // iOS 17 can report a partially visible option as hittable even
            // when its tap point lands in the bottom system gesture area.
            revealFully(from: option, through: option, in: app)
            option.tap()
            if option.isSelected != selected { captureFailure("Manual-option-not-applied", app) }
            XCTAssertEqual(option.isSelected, selected, "The draft must reflect the chosen option before cancelling.")
        }

        tap(app.buttons["today.addRecord"], in: app)
        tap(app.buttons["recap.cancel"], in: app)
        XCTAssertTrue(app.buttons["today.addRecord"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Discard"].exists)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
        tap(app.buttons["today.addRecord"], in: app)
        selectOption("recap.kind.Solo")
        tap(app.buttons["recap.cancel"], in: app)
        cancelConfirmation("Edit", destructiveAction: "Discard", in: app)
        XCTAssertTrue(app.buttons["recap.saveToolbar"].isHittable)
        selectOption("recap.kind.Together")
        tap(app.buttons["recap.cancel"], in: app)
        XCTAssertTrue(app.buttons["today.addRecord"].waitForExistence(timeout: 10), "Reverting all changes should restore a clean draft.")
        tap(app.buttons["today.addRecord"], in: app)
        for (changed, original) in [
            ("recap.mood.Happy", "recap.mood.Calm"),
            ("recap.rating.5", "recap.rating.4"),
            ("recap.tag.Relaxed", "recap.tag.Relaxed")
        ] {
            selectOption(changed)
            tap(app.buttons["recap.cancel"], in: app)
            cancelConfirmation("Edit", destructiveAction: "Discard", in: app)
            XCTAssertTrue(app.buttons[changed].isSelected, "Keeping the draft must preserve the selection.")
            selectOption(original, selected: changed != original)
            tap(app.buttons["recap.cancel"], in: app)
            XCTAssertTrue(app.buttons["today.addRecord"].waitForExistence(timeout: 10))
            tap(app.buttons["today.addRecord"], in: app)
        }
        let shortNote = "Synthetic kept draft"
        tap(app.textViews["recap.note"], in: app)
        app.textViews["recap.note"].typeText(shortNote)
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        tap(app.buttons["recap.cancel"], in: app)
        cancelConfirmation("Edit", destructiveAction: "Discard", in: app)
        XCTAssertEqual(app.textViews["recap.note"].value as? String, shortNote)
        tap(app.buttons["recap.cancel"], in: app)
        tap(app.buttons["Discard"], in: app)
        XCTAssertTrue(app.buttons["today.addRecord"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
        tap(app.buttons["today.addRecord"], in: app)
        XCTAssertFalse(app.buttons["session.finish"].exists, "Manual entry must not start the timer.")
        tap(app.buttons["recap.yesterday"], in: app)
        replaceNumber(app.textFields["recap.minutes"], with: "17", in: app)
        replaceNumber(app.textFields["recap.seconds"], with: "60", in: app)
        XCTAssertFalse(app.buttons["recap.saveToolbar"].isEnabled, "Toolbar saving must enforce the same timing validation.")
        replaceNumber(app.textFields["recap.seconds"], with: "9", in: app)
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        let longNote = Array(repeating: "Synthetic recovery note.", count: 18).joined(separator: "\n")
        tap(app.textViews["recap.note"], in: app)
        app.textViews["recap.note"].typeText(longNote)
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        revealFully(from: app.textFields["recap.minutes"], through: app.textFields["recap.seconds"], in: app)
        capture("Manual-entered-en", app)
        tap(app.buttons["recap.saveToolbar"], in: app)
        recoverFailedSave(app: app)
        XCTAssertEqual(app.textFields["recap.minutes"].value as? String, "17")
        XCTAssertEqual(app.textFields["recap.seconds"].value as? String, "9")
        reveal(app.textViews["recap.note"], in: app)
        XCTAssertEqual(app.textViews["recap.note"].value as? String, longNote)
        tap(app.buttons["recap.saveToolbar"], in: app)
        XCTAssertTrue(app.buttons["today.addRecord"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["today.clearDateFilter"].exists, "A saved past entry must be shown on its actual date, even outside the three recent entries.")
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)

        tap(app.buttons["today.chooseDate"], in: app)
        tap(app.buttons["today.selectToday"], in: app)
        tap(app.buttons["today.applyDate"], in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 0)
        capture("Today-filter-empty-en", app)
        tap(app.buttons["today.clearDateFilter"], in: app)
        XCTAssertEqual(app.buttons.matching(identifier: "moment.row").count, 1)

        app.terminate()
        app.launch()
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        XCTAssertTrue(app.buttons["detail.editToolbar"].isHittable)
        capture("Long-detail-top-en", app)
        tap(app.buttons["detail.editToolbar"], in: app)
        XCTAssertEqual(app.textFields["recap.minutes"].value as? String, "17")
        XCTAssertEqual(app.textFields["recap.seconds"].value as? String, "9")
        reveal(app.textViews["recap.note"], in: app)
        XCTAssertEqual(app.textViews["recap.note"].value as? String, longNote)
        replaceNumber(app.textFields["recap.minutes"], with: "18", in: app)
        tap(app.buttons["recap.dismissKeyboard"], in: app)
        tap(app.buttons["recap.cancel"], in: app)
        tap(app.buttons["Discard"], in: app)
        tap(app.buttons["detail.editToolbar"], in: app)
        XCTAssertEqual(app.textFields["recap.minutes"].value as? String, "17")
        XCTAssertEqual(app.textFields["recap.seconds"].value as? String, "9")
        tap(app.buttons["recap.cancel"], in: app) // Unchanged edit exits directly.
        XCTAssertTrue(app.buttons["detail.editToolbar"].waitForExistence(timeout: 10))
    }

    private func replaceNumber(_ field: XCUIElement, with value: String, in app: XCUIApplication) {
        reveal(field, in: app)
        waitForStableFrame(field, requireHittable: true, message: "Numeric input must settle before one tap.")
        field.tap()
        let keyboard = app.keyboards.firstMatch
        guard keyboard.waitForExistence(timeout: 10) else {
            captureFailure("Numeric-keyboard-unavailable-\(field.identifier)", app)
            return XCTFail("A single numeric-field tap must present the software keyboard.")
        }
        waitForStableFrame(keyboard, message: "Numeric keyboard must settle before typing.")
        guard let current = field.value as? String else {
            captureFailure("Numeric-value-unavailable-\(field.identifier)", app)
            return XCTFail("Numeric input must expose its current editable value.")
        }
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + value)
        // A remote accessibility value query can itself take several seconds.
        // Inspect its result before the next deadline check; do not lose a
        // matching value because the expectation's timer fired during a query.
        let valueDeadline = Date().addingTimeInterval(15)
        var observed = field.value as? String
        while observed != value && Date() < valueDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            observed = field.value as? String
        }
        guard observed == value else {
            print("Numeric value mismatch: identifier=\(field.identifier), expected=\(value), observed=\(observed ?? "<unavailable>").")
            captureFailure("Numeric-value-mismatch-\(field.identifier)", app)
            return XCTFail("Numeric typing must publish the exact requested value.")
        }
    }

    private func checkManualNoteDraft(language: String, expanded: Bool, app: XCUIApplication) {
        tap(app.buttons["today.addRecord"], in: app)
        let minutes = app.textFields["recap.minutes"]
        replaceNumber(minutes, with: "1", in: app)
        dismissRecapKeyboard(language: language, app: app)

        let note = app.textViews["recap.note"]
        let draft = "Test draft\nKeep this"
        tap(note, in: app)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        note.typeText(draft)
        let done = app.buttons["recap.dismissKeyboard"]
        XCTAssertTrue(done.isHittable)
        assertToolbarTarget(done)
        let count = app.staticTexts["recap.noteCount"]
        XCTAssertTrue(count.exists)
        let countFrame = count.frame
        let dismissFrame = done.frame
        let clearOfAccessory = !countFrame.isEmpty && countFrame.maxX <= dismissFrame.minX + 0.000001
        if !clearOfAccessory {
            print("Keyboard metadata geometry: count=\(countFrame), dismiss=\(dismissFrame).")
            captureFailure("Keyboard-counter-overlap-\(language)", app)
        }
        XCTAssertTrue(clearOfAccessory, "The note count must stay clear of the floating keyboard action.")
        captureSystem("Manual-note-keyboard-\(language)", app)
        dismissRecapKeyboard(language: language, app: app)
        XCTAssertEqual(note.value as? String, draft)

        tap(app.buttons["recap.cancel"], in: app)
        let discard = language == "en" ? "Discard" : "放弃"
        let keep = language == "en" ? "Edit" : "继续编辑"
        captureVisibleConfirmation("Manual-note-confirm-\(language)", keep: keep, discard: discard, app: app)
        cancelConfirmation(language == "en" ? "Edit" : "继续编辑",
            destructiveAction: discard, in: app)
        XCTAssertEqual(note.value as? String, draft)
        XCTAssertEqual(minutes.value as? String, "1")
        let save = app.buttons["recap.saveToolbar"]
        XCTAssertTrue(save.isEnabled && save.isHittable)
        revealFully(from: note, through: note, in: app)
        XCTAssertGreaterThanOrEqual(note.frame.minX, app.windows.firstMatch.frame.minX)
        XCTAssertLessThanOrEqual(note.frame.maxX, app.windows.firstMatch.frame.maxX)
        XCTAssertGreaterThanOrEqual(note.frame.height, expanded ? 160 : 96)
        capture("Manual-note-retained-\(language)", app)
        tap(app.buttons["recap.cancel"], in: app)
        XCTAssertTrue(app.buttons[discard].waitForExistence(timeout: 10))
        tap(app.buttons[discard], in: app)
        XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
    }

    private func captureVisibleConfirmation(_ name: String, keep: String, discard: String, app: XCUIApplication) {
        let alert = app.alerts.firstMatch
        guard alert.waitForExistence(timeout: 10) else {
            captureFailure("Confirmation-missing-\(name)", app)
            return XCTFail("The confirmation did not appear.")
        }
        waitForStableFrame(alert, message: "Confirmation never settled: \(name)")
        let window = app.windows.containing(.button, identifier: keep).firstMatch
        guard window.exists else {
            captureFailure("Confirmation-window-missing-\(name)", app)
            return XCTFail("No window contains the confirmation action.")
        }
        let viewport = window.frame
        for label in [keep, discard] {
            let action = alert.buttons[label]
            let frame = action.frame
            let tolerance: CGFloat = 0.000001
            let visible = !viewport.isEmpty && !frame.isEmpty
                && frame.minX >= viewport.minX - tolerance && frame.maxX <= viewport.maxX + tolerance
                && frame.minY >= viewport.minY - tolerance && frame.maxY <= viewport.maxY + tolerance
            let hittable = action.isHittable
            if !visible || !hittable || frame.width < 44 - tolerance || frame.height < 44 - tolerance {
                print("Confirmation geometry: name=\(name), action=\(label), frame=\(frame), viewport=\(viewport), alert=\(alert.frame), hittable=\(hittable).")
                captureFailure("Confirmation-invalid-\(name)", app)
            }
            XCTAssertTrue(visible && hittable, "Both confirmation actions must be fully visible without scrolling.")
            assertToolbarTarget(action)
        }
        captureSystem(name, app)
    }

    private func dismissRecapKeyboard(language: String, app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        guard keyboard.exists && keyboard.isHittable else {
            captureFailure("Keyboard-not-visible-before-Done-\(language)", app)
            return XCTFail("Actual typing must show an operable software keyboard before Done.")
        }
        let done = app.buttons["recap.dismissKeyboard"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertEqual(done.label, language == "en" ? "Done" : "完成")
        XCTAssertTrue(done.isEnabled && done.isHittable)
        let target = done.frame
        if target.width < 44 - 0.000001 || target.height < 44 - 0.000001 {
            captureFailure("Keyboard-target-invalid-\(language)", app)
        }
        assertToolbarTarget(done)
        let window = app.windows.firstMatch.frame
        XCTAssertTrue(window.contains(done.frame))
        done.tap()
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            // iPad can retain a non-hittable Keyboard with all keys below
            // the screen after dismissal. Existence is not visibility.
            let remainingKeyboard = app.keyboards.firstMatch
            // Phone keyboards leave the hierarchy. Observe that single state
            // instead of resolving isHittable after an existence snapshot
            // that may already be stale during the dismissal animation.
            if UIDevice.current.userInterfaceIdiom != .pad { return !remainingKeyboard.exists }
            return !remainingKeyboard.exists || !remainingKeyboard.isHittable
        }, object: nil)
        // Hosted simulators can report a stale keyboard while UIKit completes
        // dismissal. Keep the one tap and wait for the keyboard's final state.
        let result = XCTWaiter.wait(for: [closed], timeout: 15)
        if result != .completed {
            // The keyboard or its Done accessory may already have vanished.
            // Capture the whole current screen/tree without querying them.
            print("Keyboard dismissal diagnostic: locale=\(language), wait result=\(result).")
            captureFailure("Keyboard-dismissal-incomplete-\(language)", app)
        }
        XCTAssertEqual(result, .completed, "Done must hide the operable software keyboard after the actual tap.")
        XCTAssertFalse(app.alerts.firstMatch.exists, "A blocking alert must not substitute for keyboard dismissal.")
        print("Verified software keyboard dismissal after actual typing. Locale: \(language).")
    }

    private func chooseMomentFilter(_ label: String, in app: XCUIApplication) {
        let segment = app.segmentedControls.buttons[label]
        if segment.exists {
            tap(segment, in: app)
        } else {
            tap(app.buttons["timeline.filter"], in: app)
            let option = app.buttons[label].firstMatch
            // A menu is a native presentation, not content to reveal by
            // swiping the underlying timeline while it is still appearing.
            guard option.waitForExistence(timeout: 10) else {
                captureFailure("Timeline-filter-unavailable", app)
                return XCTFail("The requested native filter option did not appear: \(label)")
            }
            XCTAssertTrue(option.isEnabled)
            option.tap()
        }
    }

    private func makeApp(language: String = "en", storeID: UUID = UUID(), failFirstSave: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", "(\(language))",
            "-AppleLocale", language == "en" ? "en_US" : "zh_CN",
            "-pm-ui-test-store", storeID.uuidString
        ]
        if failFirstSave { app.launchArguments.append("-pm-ui-test-fail-save-once") }
        return app
    }

    private func recoverFailedSave(language: String = "en", captureScenes: Bool = false, app: XCUIApplication) {
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts[language == "en" ? "Not saved" : "尚未保存"].exists)
        let edit = alert.buttons[language == "en" ? "Edit" : "继续编辑"]
        let reloadAction = alert.buttons[language == "en" ? "Reload" : "重新读取"]
        for action in [edit, reloadAction] {
            XCTAssertTrue(action.isHittable, "Recovery actions must be visible before scrolling the alert.")
            XCTAssertGreaterThanOrEqual(action.frame.minY, app.windows.firstMatch.frame.minY)
            XCTAssertLessThanOrEqual(action.frame.maxY, app.windows.firstMatch.frame.maxY)
        }
        if captureScenes { capture("Save-error-\(language)", app) }
        tap(edit, in: app)
        let reload = app.buttons["recap.reloadToolbar"]
        XCTAssertTrue(reload.waitForExistence(timeout: 5))
        XCTAssertTrue(reload.isHittable)
        XCTAssertTrue(reload.isEnabled)
        XCTAssertEqual(reload.label, language == "en" ? "Reload journal" : "重新读取记录")
        assertToolbarTarget(reload)
        XCTAssertFalse(app.buttons["recap.save"].isEnabled)
        if captureScenes { capture("Save-recovery-\(language)", app) }
        tap(reload, in: app)
        let save = app.buttons["recap.saveToolbar"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertTrue(save.isEnabled, "Reload must preserve a valid draft and require an explicit save.")
    }

    private func selectTab(_ english: String, _ chinese: String, language: String = "en", app: XCUIApplication) {
        let label = language == "en" ? english : chinese
        let tab = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "Missing tab: \(label)")
        tab.tap()
        let destination: XCUIElement
        switch english {
        case "Timeline": destination = app.staticTexts["timeline.resultCount"]
        case "Review": destination = app.staticTexts["weekReview.range"]
        case "Settings": destination = app.buttons["settings.export"]
        default: destination = app.buttons["today.startMoment"]
        }
        guard destination.waitForExistence(timeout: 15) else {
            captureFailure("Tab-destination-unavailable", app)
            return XCTFail("The selected tab did not present its content: \(english)")
        }
    }

    private func assertToolbarTarget(_ control: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        // Snapshot coordinates can differ from 44 by one floating-point ULP.
        // A millionth of a point is below a display pixel; 36pt still fails.
        let tolerance: CGFloat = 0.000001
        XCTAssertGreaterThanOrEqual(control.frame.width + tolerance, 44, file: file, line: line)
        XCTAssertGreaterThanOrEqual(control.frame.height + tolerance, 44, file: file, line: line)
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        // A returned screen retains its scroll position. Existing controls can
        // be above it; lazy controls not yet created are searched below it.
        for attempt in 0..<16 {
            let exists = element.waitForExistence(timeout: 0.5)
            let window = app.windows.firstMatch
            let viewport = window.frame
            guard !viewport.isEmpty, !viewport.isInfinite, !viewport.isNull else { continue }
            let keyboard = app.keyboards.firstMatch
            let frame = exists ? element.frame : .zero
            let center = CGPoint(x: frame.midX, y: frame.midY)
            let keyboardCoversCenter = keyboard.exists && keyboard.frame.contains(center)
            let footerTop = fixedFooterTop(ignoring: element, in: app)
            let footerCoversCenter = footerTop.map { center.y >= $0 } ?? false
            let tabBar = app.tabBars.firstMatch
            let tabCoversCenter = tabBar.exists && tabBar.isHittable && tabBar.frame.contains(center)
            let canTap = exists && element.isHittable && viewport.contains(center) &&
                !keyboardCoversCenter && !footerCoversCenter && !tabCoversCenter
            // Keep visible controls on the normal fast path. Only a fixed
            // Settings result requires the extra scroll-ownership query.
            if canTap && !app.buttons["settings.dismissBackupStatus"].exists {
                if element.identifier == "settings.deleteAll" {
                    print("Verified Settings delete reachability. Scroll drags: \(attempt).")
                }
                return
            }
            let scroll = scrollSurface(containing: element, in: app)
            // A fixed result banner can cover a control that still reports
            // hittable within the window. Require its center inside its own
            // scroll viewport; toolbar and native dialog actions have no owner.
            let hasScrollOwner = canTap && !element.identifier.isEmpty &&
                app.scrollViews.containing(.any, identifier: element.identifier).firstMatch.exists
            let visibleContent = hasScrollOwner ? scroll.frame.intersection(viewport) : viewport
            if canTap, visibleContent.contains(center) {
                if element.identifier == "settings.deleteAll" {
                    print("Verified Settings delete reachability. Scroll drags: \(attempt).")
                }
                return
            }
            if exists, !frame.isEmpty, scroll.exists {
                let top = max(scroll.frame.minY, app.navigationBars.firstMatch.frame.maxY) + 12
                var bottom = min(scroll.frame.maxY, viewport.maxY) - 12
                if keyboard.exists { bottom = min(bottom, keyboard.frame.minY - 12) }
                if tabBar.exists, tabBar.isHittable, tabBar.frame.midY > viewport.midY {
                    bottom = min(bottom, tabBar.frame.minY - 12)
                }
                if let footerTop { bottom = min(bottom, footerTop - 12) }
                guard bottom > top + 44 else { return XCTFail("No usable scroll viewport for \(element)") }
                let middle = (top + bottom) / 2
                let limit = (bottom - top) * 0.4
                let delta = max(-limit, min(limit, middle - frame.midY))
                let start = window.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: scroll.frame.intersection(viewport).midX - viewport.minX,
                        dy: middle - viewport.minY))
                let end = start.withOffset(CGVector(dx: 0, dy: delta))
                let fixedFeedback = app.buttons["settings.dismissBackupStatus"].exists &&
                    !app.scrollViews.containing(.button, identifier: "settings.dismissBackupStatus").firstMatch.exists
                let nearTarget = abs(middle - frame.midY) <= (bottom - top) * 3
                if fixedFeedback {
                    print("Revealing below fixed feedback. Control: \(element.identifier); frame: \(frame); usable top/bottom: \(top)/\(bottom); delta: \(delta); precise: \(nearTarget).")
                }
                if fixedFeedback && nearTarget {
                    // A large fixed notice leaves a narrow scroll viewport.
                    // End this normal drag at rest instead of releasing a
                    // fast flick that can carry the target past that viewport.
                    start.press(forDuration: 0.05, thenDragTo: end,
                        withVelocity: .slow, thenHoldForDuration: 0.2)
                } else {
                    start.press(forDuration: 0.05, thenDragTo: end)
                }
            } else {
                window.swipeUp()
            }
        }
        captureFailure("Control-unreachable", app)
        XCTFail("Control is unreachable after scrolling: \(element)")
    }

    private func scrollSurface(containing element: XCUIElement, in app: XCUIApplication) -> XCUIElement {
        if element.exists, !element.identifier.isEmpty {
            let owners = app.scrollViews.containing(.any, identifier: element.identifier)
            if let visible = owners.allElementsBoundByIndex.first(where: { $0.isHittable }) { return visible }
            if owners.firstMatch.exists { return owners.firstMatch }
        }
        return app.scrollViews.firstMatch
    }

    private func fixedFooterTop(ignoring element: XCUIElement, in app: XCUIApplication) -> CGFloat? {
        guard !app.alerts.firstMatch.exists else { return nil }
        if element.exists, element.identifier == "backup.merge" { return nil }
        let footers = app.buttons.matching(identifier: "backup.merge").allElementsBoundByIndex
        // Reserve the visible button and its 12pt top safe-area padding.
        return footers.first(where: { $0.isHittable }).map { $0.frame.minY - 12 }
    }

    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        reveal(element, in: app)
        let homeDestination: String?
        switch element.identifier {
        case "today.startMoment": homeDestination = "session.pauseResume"
        case "today.addRecord": homeDestination = "recap.saveToolbar"
        default: homeDestination = nil
        }
        element.tap()
        if let homeDestination,
           !app.buttons[homeDestination].waitForExistence(timeout: 15) {
            captureFailure("Home-action-destination-unavailable", app)
            XCTFail("A single Home action did not present its destination: \(homeDestination)")
        }
    }

    func testTimelineLongSearchWrapsAndFindsTheRecord() {
        let tag = "Winter walks by the river and letters from home"
        let chineseQuery = "周末沿着河边散步去书店买一本诗集再回家一起喝茶"
        let app = makeApp()
        app.launchArguments.append("-pm-ui-test-review-comparison-fixture")
        app.launchEnvironment["PM_UI_TEST_REVIEW_LONG_TAG"] = tag
        app.launch()
        defer { UIPasteboard.general.items = [] }
        UIPasteboard.general.string = chineseQuery
        selectTab("Timeline", "时间线", language: "en", app: app)
        let open = app.buttons["timeline.openExpandedSearch"]
        guard open.waitForExistence(timeout: 6) else {
            let nativeSearch = revealTimelineSearch(in: app)
            tap(nativeSearch, in: app)
            nativeSearch.typeText(tag)
            _ = submitTimelineSearch(language: "en", app: app)
            captureFailure("Timeline-en-LongSearch-baseline", app)
            return XCTFail("At accessibility sizes there must be an entry to search in a wrapping field.")
        }
        tap(open, in: app)
        let field = app.descendants(matching: .any).matching(identifier: "timeline.expandedSearch.field").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        tap(field, in: app)
        let shortFieldHeight = field.frame.height
        field.typeText(tag)
        let wraps = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            field.value as? String == tag && field.frame.height >= shortFieldHeight + 18
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [wraps], timeout: 10), .completed)
        capture("Timeline-en-LongSearch-editing", app, stableSurface: field)
        let keyboard = app.keyboards.firstMatch
        let paste = app.descendants(matching: .any).matching(identifier: "timeline.expandedSearch.paste").firstMatch
        let clear = app.buttons["timeline.expandedSearch.clear"]
        let apply = app.buttons["timeline.expandedSearch.apply"]
        let reachable = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard keyboard.exists else { return false }
            let assistant = app.otherElements["SystemInputAssistantView"].firstMatch
            let assistantFrame = assistant.exists ? assistant.frame : .zero
            let keyboardTop = assistantFrame.isEmpty || !assistantFrame.intersects(app.frame)
                ? keyboard.frame.minY : min(keyboard.frame.minY, assistantFrame.minY)
            let actionsReachable = [paste, clear, apply].allSatisfy {
                $0.exists && $0.isHittable && $0.isEnabled && $0.frame.maxY <= keyboardTop + 1
            }
            return actionsReachable && field.frame.maxY <= min(paste.frame.minY, clear.frame.minY) + 1
        }, object: nil)
        guard XCTWaiter.wait(for: [reachable], timeout: 8) == .completed else {
            captureFailure("Timeline-en-LongSearch-keyboard-actions-obscured", app)
            return XCTFail("The complete long query and its actions must fit above the software keyboard.")
        }
        clear.tap()
        XCTAssertNotEqual(field.value as? String, tag)
        XCTAssertTrue(keyboard.exists, "Clearing a draft must keep the keyboard ready.")
        paste.tap()
        let pasted = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            keyboard.exists && field.value as? String == chineseQuery
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [pasted], timeout: 8), .completed)
        capture("Timeline-zh-Hans-LongSearch-keyboard-actions", app, stableSurface: field)
        clear.tap()
        field.typeText(tag)
        XCTAssertEqual(field.value as? String, tag)
        apply.tap()
        let complete = app.buttons["timeline.fullQuery"]
        revealFully(from: complete, through: complete, in: app)
        XCTAssertEqual(complete.value as? String, tag)
        XCTAssertEqual(app.staticTexts["timeline.resultCount"].label, "1 moment")
        capture("Timeline-en-LongSearch-results", app, stableSurface: complete)
        tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
        let note = app.staticTexts["detail.note"]
        reveal(note, in: app)
        XCTAssertEqual(note.label, "previous-month-second-entry")
    }

    func testExpandedTimelineSearchEditsClearsAndRetainsFilters() {
        for (language, tag) in [("en", "Winter walks by the river and letters from home"),
                                ("zh-Hans", "周末沿着河边散步去书店买一本诗集再回家一起喝茶")] {
            let english = language == "en"
            let app = makeApp(language: language)
            let screenshot = "Timeline-\(language)-LongSearch"
            app.launchArguments.append("-pm-ui-test-review-comparison-fixture")
            app.launchEnvironment["PM_UI_TEST_REVIEW_LONG_TAG"] = tag
            app.launch()
            defer {
                if !english { UIPasteboard.general.items = [] }
                app.terminate()
            }
            selectTab("Timeline", "时间线", language: language, app: app)
            let open = app.buttons["timeline.openExpandedSearch"]
            let fullQuery = app.buttons["timeline.fullQuery"]
            let count = app.staticTexts["timeline.resultCount"]
            let field = app.descendants(matching: .any).matching(identifier: "timeline.expandedSearch.field").firstMatch
            let apply = app.buttons["timeline.expandedSearch.apply"]
            let clearDraft = app.buttons["timeline.expandedSearch.clear"]

            func enter(_ text: String) {
                tap(field, in: app)
                if english {
                    field.typeText(text)
                } else {
                    UIPasteboard.general.string = text
                    let paste = app.descendants(matching: .any).matching(identifier: "timeline.expandedSearch.paste").firstMatch
                    let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                        paste.exists && paste.isHittable && paste.isEnabled
                    }, object: nil)
                    guard XCTWaiter.wait(for: [ready], timeout: 8) == .completed else {
                        captureFailure("\(screenshot)-paste-unavailable", app)
                        return XCTFail("The native paste action must accept the Chinese query.")
                    }
                    paste.tap()
                }
                let entered = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    field.exists && field.value as? String == text
                }, object: nil)
                XCTAssertEqual(XCTWaiter.wait(for: [entered], timeout: 8), .completed)
            }

            func assertCount(_ expected: Int) {
                let label = english ? (expected == 1 ? "1 moment" : "\(expected) moments") : "\(expected) 条记录"
                let updated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    !apply.exists && count.exists && count.label == label
                }, object: nil)
                XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 10), .completed)
            }

            tap(open, in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 8))
            let shortHeight = field.frame.height
            let wrongQuery = tag + "z"
            enter(wrongQuery)
            XCTAssertGreaterThan(field.frame.height, shortHeight + 18)
            tap(apply, in: app)
            assertCount(0)
            XCTAssertEqual(fullQuery.value as? String, wrongQuery)
            tap(fullQuery, in: app)
            guard clearDraft.waitForExistence(timeout: 7) else {
                captureFailure("\(screenshot)-clearing-unavailable", app)
                return XCTFail("The expanded editor must offer a direct action to replace its query.")
            }
            XCTAssertEqual(field.value as? String, wrongQuery)
            tap(clearDraft, in: app)
            enter(tag)
            capture("\(screenshot)-corrected", app, stableSurface: field)
            tap(apply, in: app)
            assertCount(1)
            XCTAssertEqual(fullQuery.value as? String, tag)
            revealFully(from: fullQuery, through: fullQuery, in: app)
            capture("\(screenshot)-matched", app, stableSurface: fullQuery)

            tap(app.buttons.matching(identifier: "moment.row").firstMatch, in: app)
            let note = app.staticTexts["detail.note"]
            reveal(note, in: app)
            XCTAssertEqual(note.label, "previous-month-second-entry")
            capture("\(screenshot)-detail", app, stableSurface: note)
            goBack(app)
            tap(fullQuery, in: app)
            tap(clearDraft, in: app)
            tap(app.buttons["timeline.expandedSearch.cancel"], in: app)
            assertCount(1)
            XCTAssertEqual(fullQuery.value as? String, tag, "Cancel must preserve the active query.")

            tap(app.buttons["timeline.dateAndTag"], in: app)
            tap(app.buttons["timeline.dateRange.enabled"], in: app)
            tap(app.buttons["timeline.tagFilter"], in: app)
            tap(app.buttons["timeline.tags.option.Connected"], in: app)
            tap(app.buttons["timeline.tags.done"], in: app)
            tap(app.buttons["timeline.dateAndTag.apply"], in: app)
            assertCount(0)
            tap(app.buttons["timeline.clearQuery"], in: app)
            assertCount(1)
            XCTAssertFalse(fullQuery.exists)
            let retainedSummary = app.staticTexts["timeline.dateAndTag.summary"]
            XCTAssertTrue(retainedSummary.waitForExistence(timeout: 8))
            XCTAssertEqual(retainedSummary.label.components(separatedBy: " · ").count, 2)
            capture("\(screenshot)-cleared", app, stableSurface: count)
            tap(app.buttons["timeline.dateAndTag"], in: app)
            let dateToggle = app.buttons["timeline.dateRange.enabled"]
            XCTAssertTrue(dateToggle.waitForExistence(timeout: 8))
            XCTAssertEqual(dateToggle.label, english ? "Remove date range" : "移除日期范围")
            tap(app.buttons["timeline.tagFilter"], in: app)
            XCTAssertTrue(app.buttons["timeline.tags.option.Connected"].isSelected)
            tap(app.buttons["timeline.tags.done"], in: app)
            tap(app.buttons["timeline.dateAndTag.apply"], in: app)
            tap(app.buttons["timeline.clearFilters"], in: app)
            assertCount(3)
        }
    }

    func testTimelineSearchLayoutInBothLanguages() {
        for language in ["en", "zh-Hans"] {
            let app = makeApp(language: language)
            app.launch()
            tap(app.buttons["today.addRecord"], in: app)
            tap(app.buttons["recap.saveToolbar"], in: app)
            XCTAssertTrue(app.buttons["today.startMoment"].waitForExistence(timeout: 10))
            selectTab("Timeline", "时间线", language: language, app: app)
            checkTimelineSearch(language: language, app: app)
            app.terminate()
        }
    }

    private func checkTimelineSearch(language: String, app: XCUIApplication) {
        let scope = app.staticTexts["timeline.searchScope"]
        let total = app.staticTexts["timeline.resultCount"]
        let one = language == "en" ? "1 moment" : "1 条记录"
        reveal(total, in: app)
        XCTAssertEqual(total.label, one)
        capture("Timeline-\(language)", app, stableSurface: total)

        let search = app.searchFields.firstMatch
        reveal(search, in: app)
        XCTAssertEqual(search.placeholderValue, language == "en" ? "Search moments" : "搜索记录")
        tap(search, in: app)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(scope.waitForExistence(timeout: 5))
        XCTAssertEqual(scope.label, language == "en" ? "Date, type, mood, or tag" : "搜索日期、类型、感受或标签")
        XCTAssertGreaterThan(scope.frame.height, 0)
        XCTAssertGreaterThanOrEqual(scope.frame.minX, app.windows.firstMatch.frame.minX)
        XCTAssertLessThanOrEqual(scope.frame.maxX, app.windows.firstMatch.frame.maxX)
        assertSearchCountAboveKeyboard(total, app: app)
        capture("Timeline-search-ready-\(language)", app)

        // ASCII queries exercise both localized interfaces without claiming IME
        // composition coverage. The gallery's saved record has the Calm mood.
        let query = "no-matching-mood"
        search.typeText(query)
        let empty = language == "en" ? "0 moments" : "0 条记录"
        let updated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            total.exists && total.label == empty
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 10), .completed)
        assertSearchCountAboveKeyboard(total, app: app)
        capture("Timeline-search-empty-\(language)", app)

        submitEmptyTimelineSearch(query: query, expectedCount: empty, language: language, app: app)

        guard let editingSearch = replaceTimelineSearchQuery(query, language: language, app: app) else { return }
        let matched = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            total.exists && total.label == one
        }, object: nil)
        let matchedResult = XCTWaiter.wait(for: [matched], timeout: 10)
        if matchedResult != .completed { captureFailure("Timeline-match-update-unavailable-\(language)", app) }
        XCTAssertEqual(matchedResult, .completed)
        XCTAssertEqual(editingSearch.value as? String, "Calm")
        assertSearchCountAboveKeyboard(total, app: app)
        capture("Timeline-search-matched-\(language)", app)

        submitMatchedTimelineSearch(expectedCount: one, language: language, app: app)

        tap(app.buttons["timeline.clearFilters"], in: app)
        let cleared = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            total.exists && total.label == one && !app.keyboards.firstMatch.exists &&
                !app.buttons["timeline.clearFilters"].exists
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [cleared], timeout: 10), .completed)
        // Native phone search collapses after the body scrolls to Clear filters.
        // Reveal it with the normal scroll gesture before reading its value.
        let clearedSearch = revealTimelineSearch(in: app)
        let placeholder = language == "en" ? "Search moments" : "搜索记录"
        XCTAssertEqual(clearedSearch.placeholderValue, placeholder)
        let clearedValue = clearedSearch.value as? String
        XCTAssertTrue(clearedValue == "" || clearedValue == placeholder,
            "Revealing the inactive search field must show an empty query.")
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        reveal(total, in: app)
        capture("Timeline-search-cleared-\(language)", app)
        print("Verified short search prompt, scope, empty/matched queries and clear keyboard dismissal. Locale: \(language).")
        print("Verified visible keyboard result count and query-preserving search submission. Locale: \(language).")
    }

    private func submitEmptyTimelineSearch(query: String, expectedCount: String, language: String, app: XCUIApplication) {
        let total = app.staticTexts["timeline.resultCount"]
        guard submitTimelineSearch(language: language, app: app) else { return }
        let submitted = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            !app.keyboards.firstMatch.exists && total.exists && total.label == expectedCount
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [submitted], timeout: 10), .completed,
            "Submitting search must hide the keyboard while preserving the zero-result query.")
        let submittedSearch = app.searchFields.firstMatch
        guard submittedSearch.value as? String == query else {
            captureFailure("Timeline-query-not-retained-\(language)", app)
            return XCTFail("The actual native search field must retain the submitted query.")
        }
        assertSubmittedEmptyStateVisible(language: language, app: app)
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        capture("Timeline-search-submitted-\(language)", app)
    }

    private func replaceTimelineSearchQuery(_ query: String, language: String, app: XCUIApplication) -> XCUIElement? {
        let editingSearch = revealTimelineSearch(in: app)
        tap(editingSearch, in: app)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(editingSearch.value as? String, query)
        // A new field tap can place the insertion point inside the old query.
        // Use its real Clear action instead of assuming the cursor is at end.
        guard let nativeClear = nativeControl(["Clear text", "清除文本", "清除文字"], app: app,
            timeout: 5, surface: editingSearch, enabledAction: true) else {
            captureFailure("Timeline-native-clear-unavailable-\(language)", app)
            XCTFail("The actual search field must expose its native text-clear action.")
            return nil
        }
        nativeClear.tap()
        let emptyField = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let value = editingSearch.value as? String
            return value == "" || value == editingSearch.placeholderValue
        }, object: nil)
        let clearedField = XCTWaiter.wait(for: [emptyField], timeout: 5)
        if clearedField != .completed { captureFailure("Timeline-native-clear-failed-\(language)", app) }
        XCTAssertEqual(clearedField, .completed)
        // Native iPad search can release focus when its text-clear action
        // collapses the expanded field. Resume editing with a real field tap.
        waitForStableFrame(editingSearch, requireHittable: true,
            message: "The cleared native search field must settle before editing resumes.")
        editingSearch.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
        editingSearch.typeText("Calm")
        guard editingSearch.value as? String == "Calm" else {
            captureFailure("Timeline-replacement-query-incorrect-\(language)", app)
            XCTFail("Native clear followed by actual typing must produce exactly Calm.")
            return nil
        }
        return editingSearch
    }

    private func submitMatchedTimelineSearch(expectedCount: String, language: String, app: XCUIApplication) {
        let total = app.staticTexts["timeline.resultCount"]
        let scope = app.staticTexts["timeline.searchScope"]
        guard submitTimelineSearch(language: language, app: app) else { return }
        let row = app.buttons.matching(identifier: "moment.row").firstMatch
        let recordVisible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            !app.keyboards.firstMatch.exists && total.exists && total.label == expectedCount && row.exists && row.isHittable
        }, object: nil)
        let matchSubmitted = XCTWaiter.wait(for: [recordVisible], timeout: 10)
        if matchSubmitted != .completed { captureFailure("Timeline-matched-result-not-revealed-\(language)", app) }
        XCTAssertEqual(matchSubmitted, .completed, "Submitting a matching query must reveal its operable record without test scrolling.")
        XCTAssertEqual(app.searchFields.firstMatch.value as? String, "Calm")
        XCTAssertLessThanOrEqual(app.buttons["timeline.clearFilters"].frame.maxY, row.frame.minY,
            "Reset controls must precede an unbounded result list, not require traversing every record.")
        XCTAssertTrue(scope.exists)
        XCTAssertLessThanOrEqual(scope.frame.maxY, row.frame.minY)
        capture("Timeline-search-match-submitted-\(language)", app)
        print("Verified submitted matching record and controls before result list. Locale: \(language).")
    }

    private func assertSearchCountAboveKeyboard(_ count: XCUIElement, app: XCUIApplication) {
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        waitForStableFrame(count, message: "The result count must settle without test scrolling while typing.")
        let frame = count.frame
        let keyboardFrame = keyboard.frame
        let assistant = app.otherElements["SystemInputAssistantView"].firstMatch
        let assistantFrame = assistant.exists ? assistant.frame : .zero
        let viewport = app.windows.firstMatch.frame
        let inputTop = !assistantFrame.isEmpty && assistantFrame.intersects(viewport)
            ? min(keyboardFrame.minY, assistantFrame.minY) : keyboardFrame.minY
        XCTAssertTrue(app.windows.firstMatch.frame.contains(frame))
        XCTAssertLessThanOrEqual(frame.maxY, inputTop,
            "The entire result count must stay above the keyboard, including its prediction/accessory strip.")
        print("Verified search count geometry. Count: \(frame); keyboard: \(keyboardFrame).")
        print("Verified search obstruction geometry. Count: \(frame); input top: \(inputTop); assistant: \(assistantFrame).")
    }

    private func assertSubmittedEmptyStateVisible(language: String, app: XCUIApplication) {
        // No test scrolling: explicit Search submission must reveal the whole
        // explanation in the product, including the line above the tab bar.
        let title = app.staticTexts["timeline.emptyTitle"]
        let message = app.staticTexts["timeline.emptyMessage"]
        XCTAssertEqual(title.label, language == "en" ? "No matching moments" : "没有找到匹配记录")
        XCTAssertEqual(message.label, language == "en"
            ? "Try another word or change the selected filter." : "试试其他关键词，或更改当前筛选条件。")
        // Derive the pixel grid from this actual window capture, rather than
        // a hardcoded device scale or the deprecated UIScreen.main context.
        let windowFrame = app.windows.firstMatch.frame
        let measurement = app.windows.firstMatch.screenshot().image
        guard windowFrame.width > 0, let bitmap = measurement.cgImage else {
            captureFailure("Timeline-pixel-measurement-unavailable-\(language)", app)
            return XCTFail("The actual window must provide native bitmap dimensions.")
        }
        let bitmapWidth: Int
        switch measurement.imageOrientation {
        case .left, .leftMirrored, .right, .rightMirrored: bitmapWidth = bitmap.height
        default: bitmapWidth = bitmap.width
        }
        let displayScale = CGFloat(bitmapWidth) / windowFrame.width
        XCTAssertTrue(displayScale.isFinite && displayScale > 0)
        func pixel(_ point: CGFloat) -> CGFloat { (point * displayScale).rounded() }
        func geometry() -> (section: CGRect, top: CGFloat, bottom: CGFloat, viewport: CGRect) {
            let viewport = app.windows.firstMatch.frame
            let navigation = app.navigationBars.firstMatch
            let top = navigation.exists ? max(viewport.minY, navigation.frame.maxY) : viewport.minY
            let tab = app.tabBars.firstMatch
            let bottom = tab.exists && tab.frame.midY > viewport.midY ? tab.frame.minY : viewport.maxY
            return (title.frame.union(message.frame), top, bottom, viewport)
        }
        func isVisible(_ value: (section: CGRect, top: CGFloat, bottom: CGFloat, viewport: CGRect)) -> Bool {
            !value.section.isEmpty && !value.section.isInfinite && !value.section.isNull &&
                pixel(value.section.minY) >= pixel(value.top) && pixel(value.section.maxY) <= pixel(value.bottom) &&
                pixel(value.section.minX) >= pixel(value.viewport.minX) && pixel(value.section.maxX) <= pixel(value.viewport.maxX)
        }
        // Keyboard disappearance can precede the product's scroll/layout
        // update. Await the real postcondition, not a delay or a test gesture.
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            title.exists && message.exists && !app.keyboards.firstMatch.exists && isVisible(geometry())
        }, object: nil)
        let ready = XCTWaiter.wait(for: [settled], timeout: 10)
        let actual = geometry()
        if ready != .completed || !isVisible(actual) {
            print("Submitted explanation not ready. Locale: \(language); wait: \(ready.rawValue); actual: \(actual).")
            captureFailure("Timeline-submitted-explanation-obscured-\(language)", app)
        }
        XCTAssertEqual(ready, .completed, "Submission must reveal the complete explanation without test scrolling.")
        XCTAssertTrue(isVisible(actual), "The full empty-result title and explanation must stay above the bottom tabs.")
        print("Verified submitted explanation visibility. Locale: \(language); section: \(actual.section); top: \(actual.top); bottom: \(actual.bottom); scale: \(displayScale); viewport: \(actual.viewport).")
    }

    private func submitTimelineSearch(language: String, app: XCUIApplication) -> Bool {
        guard let submit = nativeControl(["Search", "搜索", "search"], app: app, timeout: 5,
            surface: app.keyboards.firstMatch, enabledAction: true) else {
            captureFailure("Timeline-submit-unavailable-\(language)", app)
            XCTFail("The actual software keyboard must provide its Search submission action.")
            return false
        }
        submit.tap()
        return true
    }

    private func revealTimelineSearch(in app: XCUIApplication) -> XCUIElement {
        let search = app.searchFields.firstMatch
        for attempt in 0...4 {
            if search.exists && search.isHittable && app.windows.firstMatch.frame.contains(search.frame) {
                waitForStableFrame(search, requireHittable: true,
                    message: "The revealed native search field must settle.")
                return search
            }
            if attempt < 4 { app.scrollViews.firstMatch.swipeDown() }
        }
        captureFailure("Timeline-search-not-revealed", app)
        XCTFail("Normal scrolling must reveal the cleared native search field.")
        return search
    }

    private func waitForTimelineRows(_ count: Int, in app: XCUIApplication) {
        // Keyboard events can complete before SwiftUI publishes the next
        // accessibility snapshot. Wait for actual results, never a fixed delay.
        let updated = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.buttons.matching(identifier: "moment.row").count == count
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 5), .completed,
            "Timeline did not publish the expected record count after search changed.")
    }

    private func cancelConfirmation(_ label: String, destructiveAction: String, in app: XCUIApplication) {
        let action = app.buttons[destructiveAction].firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 10), "Confirmation must appear before cancellation.")
        let cancel = app.buttons[label].firstMatch
        if label != "Cancel" {
            // Keeping a draft or timer must be an explicit visible choice;
            // the product no longer relies on a hidden popover-cancel role.
            XCTAssertTrue(cancel.waitForExistence(timeout: 10))
            XCTAssertTrue(cancel.isHittable)
            cancel.tap()
        } else if cancel.exists && cancel.isHittable {
            cancel.tap()
        } else {
            // SDK 26 presents a popover without the role-cancel button. Dismiss
            // outside its actual frame, rather than scrolling the modal away.
            let popover = app.popovers.firstMatch
            XCTAssertTrue(popover.waitForExistence(timeout: 5), "Missing cancel action and popover.")
            let outside = [CGVector(dx: 0.05, dy: 0.5), CGVector(dx: 0.95, dy: 0.5),
                           CGVector(dx: 0.5, dy: 0.9), CGVector(dx: 0.5, dy: 0.1)]
                .map { app.windows.firstMatch.coordinate(withNormalizedOffset: $0) }
                .first { !popover.frame.insetBy(dx: -8, dy: -8).contains($0.screenPoint) }
            guard let outside else {
                XCTFail("No point outside the confirmation popover.")
                return
            }
            outside.tap()
        }
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            !action.exists
        }, object: nil)
        let result = XCTWaiter.wait(for: [dismissed], timeout: 15)
        if result != .completed { captureFailure("Confirmation-dismiss-unavailable", app) }
        XCTAssertEqual(result, .completed, "Confirmation did not dismiss.")
    }

    private func revealFully(from first: XCUIElement, through last: XCUIElement, in app: XCUIApplication,
                             settleDrag: Bool = false) {
        reveal(last, in: app)
        let scroll = scrollSurface(containing: last, in: app)
        // A hittable element may be only partly visible. Fit the complete range
        // of controls or text below the navigation bar before taking a capture.
        for _ in 0..<6 {
            XCTAssertTrue(first.exists)
            let top = max(scroll.frame.minY, app.navigationBars.firstMatch.frame.maxY) + 12
            var bottom = min(scroll.frame.maxY, app.windows.firstMatch.frame.maxY) - 12
            // Bottom tab bars overlay scroll content. A hittable center does
            // not prove the complete text is above that native surface.
            // iPad's top tab bar must not become the bottom boundary.
            let tabBar = app.tabBars.firstMatch
            if tabBar.exists, tabBar.isHittable,
               tabBar.frame.midY > app.windows.firstMatch.frame.midY {
                bottom = min(bottom, tabBar.frame.minY - 12)
            }
            if let footerTop = fixedFooterTop(ignoring: last, in: app) { bottom = min(bottom, footerTop - 12) }
            let section = first.frame.union(last.frame)
            let delta: CGFloat
            if section.minY < top {
                delta = top - section.minY
            } else if section.maxY > bottom {
                delta = bottom - section.maxY
            } else {
                return
            }
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let distance = max(24, min(200, abs(delta))) * (delta < 0 ? -1 : 1)
            let end = start.withOffset(CGVector(dx: 0, dy: distance))
            if settleDrag {
                // Stop the scroll before sampling a tall row near the tab bar.
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
            } else {
                start.press(forDuration: 0.05, thenDragTo: end)
            }
        }
        captureFailure("Content-not-fully-visible", app)
        XCTFail("Content is not fully visible: \(first), \(last)")
    }

    private func goBack(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        back.tap()
    }

    private func capture(_ name: String, _ app: XCUIApplication, stableSurface: XCUIElement? = nil) {
        // A screenshot can be taken while a SwiftUI push or scroll is still
        // animating. Require a stable scroll-surface frame across polling ticks.
        let surface = stableSurface ?? (app.alerts.firstMatch.exists ? app.alerts.firstMatch : app.scrollViews.firstMatch)
        waitForStableFrame(surface, message: "Screen never settled: \(name)")
        // Capture the physical display, including native system surfaces,
        // without depending on the application root's optional frame.
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func waitForStableFrame(_ surface: XCUIElement, requireHittable: Bool = false, message: String) {
        var lastFrame = CGRect.null
        var stableSince = Date()
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard surface.exists, !requireHittable || surface.isHittable else { return false }
            let frame = surface.frame
            guard !frame.isEmpty, !frame.isNull, !frame.isInfinite else { return false }
            if frame != lastFrame {
                lastFrame = frame
                stableSince = Date()
                return false
            }
            return Date().timeIntervalSince(stableSince) >= 0.75
        }, object: nil)
        // This is an automation sampling window, not a UI latency claim.
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 30), .completed, message)
    }
}
