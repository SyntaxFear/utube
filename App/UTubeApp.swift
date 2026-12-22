import AVFoundation
import SwiftUI

@main
struct UTubeApp: App {
    @UIApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var library: Library
    @State private var player: Player
    @State private var router = Router()
    @State private var account = Account()
    @State private var store: SongStore
    @State private var songs: SongPlayer
    @State private var youtubeOffline: YouTubeOffline
    @State private var sleep: SleepTimer
    private let remote: WidgetRemote

