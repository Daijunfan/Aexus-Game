import AppKit
import WebKit

extension Diagnostics {
    /// Exercises the normal Play window and its actual button targets without ordering it on screen.
    @MainActor static func windowCycle(options:Options) throws -> [String:Any] {
        let controller=try GameWindow(options:options)
        defer {controller.close()}
        var result:Result<[String:Any],Error>?
        let task=Task { @MainActor in
            @MainActor func view() throws -> OriginalGameView {
                guard let current=controller.surface.game as? OriginalGameView else {throw GameError("缺少游戏窗口播放器")}
                return current
            }
            @MainActor func ready(_ v:OriginalGameView,_ expected:String) async throws {
                for _ in 0..<280 {
                    if !v.isLoading,let value=try? await v.evaluateJavaScript("window.dadHost?.started ? window.dadHost.mode : ''",in:nil,contentWorld:.page) as? String,value==expected{return}
                    try await Task.sleep(for:.milliseconds(100))
                }
                throw GameError("窗口操作未载入 "+expected)
            }
            do {
                let first=try view(), initial=controller.surface.mode.state == .on ? "god":"original"
                try await ready(first,initial)
                controller.togglePause()
                guard (try await first.evaluateJavaScript("Boolean(window.dadHost.paused)",in:nil,contentWorld:.page) as? Bool)==true else{throw GameError("暂停未生效")}
                controller.togglePause()
                guard (try await first.evaluateJavaScript("Boolean(window.dadHost.paused)",in:nil,contentWorld:.page) as? Bool)==false else{throw GameError("恢复未生效")}
                let before=controller.surface.mute.title
                controller.surface.mute.performClick(nil)
                guard controller.surface.mute.title != before else{throw GameError("静音按钮未响应")}
                controller.surface.mute.performClick(nil)
                controller.surface.mode.performClick(nil)
                let switched=try view(),alternate=initial=="original" ? "god":"original"
                guard switched !== first else{throw GameError("模式切换未替换播放器")}
                try await ready(switched,alternate)
                controller.surface.restart.performClick(nil)
                let restarted=try view();guard restarted !== switched else{throw GameError("重开未替换播放器")}
                try await ready(restarted,alternate)
                let windows=NSApp.windows.filter{$0.isVisible}.count
                guard windows==0,controller.surface.stage.bounds.width>300,controller.surface.stage.bounds.height>200 else{throw GameError("窗口可见性或尺寸异常")}
                result = .success(["ok":true,"initial":initial,"switchedTo":alternate,"restart":true,"pausedAndResumed":true,"muteToggled":true,"visibleWindows":windows])
            } catch {result = .failure(error)}
        }
        defer {task.cancel()}
        let deadline=ProcessInfo.processInfo.systemUptime+95
        while result==nil && ProcessInfo.processInfo.systemUptime<deadline{_=RunLoop.main.run(mode:.default,before:Date(timeIntervalSinceNow:0.03))}
        guard let result else{throw GameError("原生窗口操作自检超时")}
        return try result.get()
    }
}
