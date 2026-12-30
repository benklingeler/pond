import AppKit

/// One day on the pond in half a minute, from five in the morning to five in the morning, so that it can loop.
final class SpeedRun {
    private static let seconds = 30, framesPerSecond = 20, firstHour = 5.0

    /// The weather from this hour on.
    private static let weather: [(hour: Double, code: Int, temperature: Double)] = [
        (5, 1, 8), (9, 2, 12), (13.5, 3, 16), (14.5, 61, 14), (16.5, 2, 15), (19.5, 1, 12), (24, 0, 9),
    ]

    private let stage = Stage(width: 490, height: 318)

    /// What a person would click at these hours.
    private lazy var clicks: [(hour: Double, act: () -> Void)] = {
        let scene = stage.scene, width = Double(scene.width)
        return [
            (7, { scene.wakeAll() }),
            (8, { scene.feedAll() }),
            (10.5, { scene.ducks[1].pet(at: scene.time) }),
            (12, { scene.kickBall() }),
            (17.5, { scene.feedAll() }),
            (21, { scene.click(x: width * 0.86, y: scene.waterline(width * 0.86) - 10) }),
            (23, { scene.sleepAll() }),
        ]
    }()

    func film(to path: String) {
        let frames = Self.seconds * Self.framesPerSecond, hoursPerFrame = 24 / Double(frames)
        stage.set(hour: Self.firstHour, code: 1, temperature: 8)
        stage.run(seconds: 1)
        stage.scene.sleepAll()

        let (ffmpeg, pipe) = (Process(), Pipe())
        ffmpeg.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        ffmpeg.arguments = [
            "ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "bgra", "-s", "\(stage.scene.width * 3)x\(stage.scene.height * 3)",
            "-r", "\(Self.framesPerSecond)", "-i", "-", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18", "-movflags", "+faststart", path,
        ]
        ffmpeg.standardInput = pipe
        try! ffmpeg.run()
        for frame in 0..<frames {
            let hour = Self.firstHour + Double(frame) * hoursPerFrame
            let weather = Self.weather.last { $0.hour <= hour }!
            stage.set(hour: hour, code: weather.code, temperature: weather.temperature)
            for click in clicks where click.hour > hour - hoursPerFrame && click.hour <= hour { click.act() }
            stage.cares.forEach { $0.pass(hoursPerFrame * 3600) }
            stage.scene.step(1.5 / Double(Self.framesPerSecond))
            pipe.fileHandleForWriting.write(stage.draw(scale: 3).dataProvider!.data! as Data)
        }
        try! pipe.fileHandleForWriting.close()
        ffmpeg.waitUntilExit()
        print("\(path) \(frames) frames")
        exit(ffmpeg.terminationStatus)
    }
}
