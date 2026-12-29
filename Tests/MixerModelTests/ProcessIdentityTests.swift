import Testing
@testable import Hlasitost

struct ProcessIdentityTests {
    @Test func recognizesWebKitHelpersOnly() {
        #expect(ProcessIdentity.isWebKitHelper(bundle: "com.apple.WebKit.GPU", executable: nil))
        #expect(ProcessIdentity.isWebKitHelper(bundle: "", executable: "/System/Library/Frameworks/WebKit.framework/Versions/A/XPCServices/com.apple.WebKit.WebContent.xpc/Contents/MacOS/com.apple.WebKit.WebContent"))
        #expect(!ProcessIdentity.isWebKitHelper(bundle: "com.apple.avconferenced", executable: "/usr/libexec/avconferenced"))
        #expect(!ProcessIdentity.isWebKitHelper(bundle: "com.apple.Safari", executable: nil))
    }

    @Test func adoptsOnlyVerifiedApplicationOwners() {
        #expect(ProcessIdentity.canAdoptWebKitOwner(helperPID: 20, ownerPID: 10, ownerBundle: "com.apple.Safari", regular: true))
        #expect(ProcessIdentity.canAdoptWebKitOwner(helperPID: 20, ownerPID: 11, ownerBundle: "com.apple.Safari.WebApp.test", regular: true))
        #expect(ProcessIdentity.canAdoptWebKitOwner(helperPID: 20, ownerPID: 12, ownerBundle: "com.example.browser", regular: true))
        #expect(!ProcessIdentity.canAdoptWebKitOwner(helperPID: 20, ownerPID: 13, ownerBundle: "com.apple.sharing.ShareSheetUI", regular: false))
        #expect(!ProcessIdentity.canAdoptWebKitOwner(helperPID: 20, ownerPID: 20, ownerBundle: "com.apple.WebKit.GPU", regular: true))
        #expect(!ProcessIdentity.canAdoptWebKitOwner(helperPID: 20, ownerPID: -1, ownerBundle: "com.apple.Safari", regular: true))
        #expect(!ProcessIdentity.canAdoptWebKitOwner(helperPID: 20, ownerPID: 11, ownerBundle: nil, regular: true))
    }
}
