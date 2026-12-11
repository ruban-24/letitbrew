import Foundation
import Testing
@testable import LetItBrewAppCore

@Suite struct MoveToApplicationsPlanTests {
    private func url(_ path: String) -> URL {
        URL(fileURLWithPath: path)
    }

    @Test func anAppOnAMountedDiskImageOffersTheOneClickMoveAndDetachesThatVolume() {
        let plan = MoveToApplicationsPlan.make(
            app: url("/Volumes/Snoozy/Snoozy.app"),
            diskImageMountPoints: [url("/Volumes/Snoozy")]
        )
        #expect(plan.screen == .moveFromDiskImage(volume: url("/Volumes/Snoozy")))
        #expect(plan.destination == url("/Applications/Snoozy.app"))
    }

    @Test func aSecondMountOfTheSameImageIsMatchedByWholeFolderNotByNamePrefix() {
        let plan = MoveToApplicationsPlan.make(
            app: url("/Volumes/Snoozy 1/Snoozy.app"),
            diskImageMountPoints: [url("/Volumes/Snoozy"), url("/Volumes/Snoozy 1")]
        )
        #expect(plan.screen == .moveFromDiskImage(volume: url("/Volumes/Snoozy 1")))
    }

    @Test func aVolumeWhoseNameStartsLikeAnotherImageIsNotThatImage() {
        let plan = MoveToApplicationsPlan.make(
            app: url("/Volumes/SnoozyBackup/Snoozy.app"),
            diskImageMountPoints: [url("/Volumes/Snoozy")]
        )
        #expect(plan.screen == .dragToApplications)
    }

    @Test func anAppOutsideApplicationsButNotOnADiskImageKeepsTheDragScreen() {
        let plan = MoveToApplicationsPlan.make(
            app: url("/Users/test/Downloads/Snoozy.app"),
            diskImageMountPoints: [url("/Volumes/Snoozy")]
        )
        #expect(plan.screen == .dragToApplications)
    }

    @Test func aTranslocatedCopyWhoseDiskImageIsUnknownKeepsTheDragScreen() {
        let plan = MoveToApplicationsPlan.make(
            app: url("/private/var/folders/xy/T/AppTranslocation/1234/d/Snoozy.app"),
            diskImageMountPoints: [url("/Volumes/Snoozy")]
        )
        #expect(plan.screen == .dragToApplications)
    }

    @Test func readsEveryMountPointFromHdiutilInfo() throws {
        let info = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>framework</key><string>670</string>
            <key>images</key>
            <array>
                <dict>
                    <key>image-path</key><string>/Users/test/Downloads/Snoozy-2.0.0.dmg</string>
                    <key>system-entities</key>
                    <array>
                        <dict><key>dev-entry</key><string>/dev/disk4</string></dict>
                        <dict>
                            <key>dev-entry</key><string>/dev/disk4s1</string>
                            <key>mount-point</key><string>/Volumes/Snoozy 1</string>
                        </dict>
                    </array>
                </dict>
                <dict>
                    <key>image-path</key><string>/Users/test/Other.dmg</string>
                    <key>system-entities</key>
                    <array>
                        <dict>
                            <key>dev-entry</key><string>/dev/disk5s1</string>
                            <key>mount-point</key><string>/Volumes/Other</string>
                        </dict>
                    </array>
                </dict>
            </array>
        </dict>
        </plist>
        """
        #expect(MoveToApplicationsPlan.diskImageMountPoints(hdiutilInfo: Data(info.utf8)).map(\.path)
            == ["/Volumes/Snoozy 1", "/Volumes/Other"])
    }

    @Test func unreadableHdiutilOutputMeansNoDiskImages() {
        #expect(MoveToApplicationsPlan.diskImageMountPoints(hdiutilInfo: Data("nope".utf8)).isEmpty)
    }
}
