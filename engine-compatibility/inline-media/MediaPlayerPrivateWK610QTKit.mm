#include "config.h"

#if ENABLE(VIDEO) && ENABLE(WK610_QTKIT_MEDIA)

#include "ContentType.h"
#include "GraphicsContext.h"
#include "MediaPlayerPrivate.h"
#include "PlatformMediaResourceLoader.h"
#include "ResourceRequest.h"
#include "ResourceResponse.h"
#include "Timer.h"
#include <wtf/FileSystem.h>
#include <wtf/RetainPtr.h>

#import <QTKit/QTKit.h>
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
#import <QTKit/QTMovieLayer.h>
#endif

namespace WebCore {

void registerWK610QTKitMediaEngine(MediaEngineRegistrar);

namespace {

class MediaPlayerPrivateWK610QTKit final : public MediaPlayerPrivateInterface {
public:
    explicit MediaPlayerPrivateWK610QTKit(MediaPlayer& player)
        : m_player(player)
        , m_timer(*this, &MediaPlayerPrivateWK610QTKit::updatePlayback)
    {
    }

    ~MediaPlayerPrivateWK610QTKit() final { cancelLoad(); }

private:
    class DownloadClient final : public PlatformMediaResourceClient {
        WTF_MAKE_FAST_ALLOCATED;
    public:
        explicit DownloadClient(MediaPlayerPrivateWK610QTKit& owner)
            : m_owner(owner)
        {
        }

        void responseReceived(PlatformMediaResource&, const ResourceResponse& response, CompletionHandler<void(ShouldContinuePolicyCheck)>&& completion) final
        {
            auto status = response.httpStatusCode();
            if (status >= 400)
                m_owner.m_downloadFailed = true;
            completion(ShouldContinuePolicyCheck::Yes);
        }

        void dataReceived(PlatformMediaResource&, const char* data, int length) final
        {
            if (m_owner.m_downloadFailed)
                return;
            while (length > 0) {
                auto written = FileSystem::writeToFile(m_owner.m_file, data, length);
                if (written <= 0) {
                    m_owner.m_downloadFailed = true;
                    return;
                }
                data += written;
                length -= written;
            }
        }

        void loadFailed(PlatformMediaResource&, const ResourceError&) final { m_owner.fail(MediaPlayer::NetworkState::NetworkError); }
        void accessControlCheckFailed(PlatformMediaResource&, const ResourceError&) final { m_owner.fail(MediaPlayer::NetworkState::NetworkError); }
        void loadFinished(PlatformMediaResource& resource, const NetworkLoadMetrics&) final
        {
            m_owner.m_corsPassed = resource.didPassAccessControlCheck();
            FileSystem::closeFile(m_owner.m_file);
            if (m_owner.m_downloadFailed)
                m_owner.fail(MediaPlayer::NetworkState::NetworkError);
            else
                m_owner.openMovie(URL::fileURLWithFileSystemPath(m_owner.m_tempPath));
        }

    private:
        MediaPlayerPrivateWK610QTKit& m_owner;
    };

    void load(const String& value) final
    {
        cancelLoad();
        m_ready = MediaPlayer::ReadyState::HaveNothing;
        m_wantsPlayback = false;
        m_corsPassed = false;
        m_downloadFailed = false;
        const URL url { URL(), value };
        if (url.isLocalFile()) {
            openMovie(url);
            return;
        }
        if (!url.protocolIsInHTTPFamily()) {
            fail(MediaPlayer::NetworkState::FormatError);
            return;
        }

        m_loader = m_player.createResourceLoader();
        if (m_loader)
            m_tempPath = FileSystem::openTemporaryFile("WKBrowserMedia"_s, m_file);
        if (!m_loader || !FileSystem::isHandleValid(m_file)) {
            fail(MediaPlayer::NetworkState::NetworkError);
            return;
        }

        m_resource = m_loader->requestResource(ResourceRequest(url), PlatformMediaResourceLoader::DisallowCaching);
        if (!m_resource) {
            fail(MediaPlayer::NetworkState::NetworkError);
            return;
        }
        m_resource->setClient(makeUnique<DownloadClient>(*this));
        m_network = MediaPlayer::NetworkState::Loading;
        m_player.networkStateChanged();
    }

#if ENABLE(MEDIA_SOURCE)
    void load(const String&, MediaSourcePrivateClient*) final { fail(MediaPlayer::NetworkState::FormatError); }
#endif
#if ENABLE(MEDIA_STREAM)
    void load(MediaStreamPrivate&) final { fail(MediaPlayer::NetworkState::FormatError); }
#endif

    void cancelLoad() final
    {
        m_timer.stop();
        if (m_resource) {
            m_resource->setClient(nullptr);
            m_resource->stop();
            m_resource = nullptr;
        }
        m_loader = nullptr;
        [m_movie.get() stop];
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
        [m_layer.get() setMovie:nil];
        m_layer = nullptr;
#endif
        m_frame = nullptr;
        m_movie = nullptr;
        m_frameMovie = nullptr;
        if (FileSystem::isHandleValid(m_file))
            FileSystem::closeFile(m_file);
        if (!m_tempPath.isEmpty()) {
            FileSystem::deleteFile(m_tempPath);
            m_tempPath = { };
        }
    }

    void fail(MediaPlayer::NetworkState state)
    {
        if (FileSystem::isHandleValid(m_file))
            FileSystem::closeFile(m_file);
        m_network = state;
        m_player.networkStateChanged();
    }

    void openMovie(const URL& url)
    {
        auto cfURL = url.createCFURL();
        NSDictionary* attributes = [NSDictionary dictionaryWithObjectsAndKeys:
            (NSURL*)cfURL.get(), QTMovieURLAttribute,
            [NSNumber numberWithBool:NO], QTMovieOpenAsyncOKAttribute,
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
            [NSNumber numberWithBool:YES], QTMovieOpenForPlaybackAttribute,
#endif
            nil];
        m_movie = adoptNS([[QTMovie alloc] initWithAttributes:attributes error:nullptr]);
        if (!m_movie) {
            fail(MediaPlayer::NetworkState::FormatError);
            return;
        }

        if (hasVideo()) {
            m_frameMovie = adoptNS([[QTMovie alloc] initWithAttributes:attributes error:nullptr]);
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
            m_layer = [QTMovieLayer layerWithMovie:m_movie.get()];
            [m_layer.get() setContentsGravity:kCAGravityResizeAspect];
#endif
        }

        updateVolume();
        m_network = MediaPlayer::NetworkState::Loaded;
        m_ready = MediaPlayer::ReadyState::HaveEnoughData;
        Ref<MediaPlayer> player(m_player);
        player->sizeChanged();
        player->durationChanged();
        player->renderingModeChanged();
        player->networkStateChanged();
        player->readyStateChanged();
        player->repaint();
        if (m_wantsPlayback)
            play();
    }

    void play() final
    {
        m_wantsPlayback = true;
        if (!m_movie)
            return;
        [m_movie.get() setRate:m_rate];
        m_timer.startRepeating(40_ms);
        m_player.playbackStateChanged();
    }

    void pause() final
    {
        m_wantsPlayback = false;
        [m_movie.get() stop];
        m_timer.stop();
        m_player.playbackStateChanged();
    }

    void updatePlayback()
    {
        Ref<MediaPlayer> player(m_player);
        if (![m_movie.get() rate])
            m_timer.stop();
        player->timeChanged();
        if (m_visible && !usingVideoLayer() && MonotonicTime::now() >= m_nextFrameTime) {
            updateSoftwareFrame();
            m_nextFrameTime = MonotonicTime::now() + 125_ms;
            player->repaint();
        }
    }

    FloatSize naturalSize() const final
    {
        NSSize size = [[m_movie.get() attributeForKey:QTMovieNaturalSizeAttribute] sizeValue];
        return { static_cast<float>(size.width), static_cast<float>(size.height) };
    }

    bool hasVideo() const final { return [[m_movie.get() attributeForKey:QTMovieHasVideoAttribute] boolValue]; }
    bool hasAudio() const final { return [[m_movie.get() attributeForKey:QTMovieHasAudioAttribute] boolValue]; }
    bool paused() const final { return !m_wantsPlayback || (m_movie && ![m_movie.get() rate]); }
    bool seeking() const final { return false; }
    void setVisible(bool visible) final { m_visible = visible; }

    bool supportsAcceleratedRendering() const final
    {
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
        return !!m_layer;
#else
        return false;
#endif
    }

    PlatformLayer* platformLayer() const final
    {
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
        return m_layer.get();
#else
        return nullptr;
#endif
    }

    bool usingVideoLayer() const { return supportsAcceleratedRendering() && m_player.renderingCanBeAccelerated(); }
    double durationDouble() const final { return seconds([m_movie.get() duration]); }
    double currentTimeDouble() const final { return seconds([m_movie.get() currentTime]); }

    void seek(const MediaTime& time) final
    {
        if (!m_movie || !std::isfinite(time.toDouble()))
            return;
        [m_movie.get() setCurrentTime:QTMakeTimeWithTimeInterval(time.toDouble())];
        m_frame = nullptr;
        Ref<MediaPlayer> player(m_player);
        player->timeChanged();
        player->repaint();
    }

    void setRate(float rate) final
    {
        m_rate = rate;
        if (m_wantsPlayback)
            [m_movie.get() setRate:m_rate];
    }

    double rate() const final { return [m_movie.get() rate]; }
    void setVolume(float volume) final { m_volume = volume; updateVolume(); }
    void setMuted(bool muted) final { m_muted = muted; updateVolume(); }
    void updateVolume() { [m_movie.get() setVolume:m_muted ? 0 : m_volume]; }
    bool didPassCORSAccessCheck() const final { return m_corsPassed; }

    MediaPlayer::NetworkState networkState() const final { return m_network; }
    MediaPlayer::ReadyState readyState() const final { return m_ready; }
    MediaTime maxMediaTimeSeekable() const final { return MediaTime::createWithDouble(durationDouble()); }
    std::unique_ptr<PlatformTimeRanges> buffered() const final
    {
        if (!m_movie)
            return makeUnique<PlatformTimeRanges>();
        return makeUnique<PlatformTimeRanges>(MediaTime::zeroTime(), maxMediaTimeSeekable());
    }

    bool didLoadingProgress() const final { return m_network == MediaPlayer::NetworkState::Loaded; }

    void updateSoftwareFrame()
    {
        if (!m_frameMovie)
            return;
        NSDictionary* attributes = [NSDictionary dictionaryWithObjectsAndKeys:
            QTMovieFrameImageTypeCGImageRef, QTMovieFrameImageType, nil];
        if (auto frame = static_cast<CGImageRef>([m_frameMovie.get() frameImageAtTime:[m_movie.get() currentTime] withAttributes:attributes error:nullptr]))
            m_frame = frame;
    }

    void paint(GraphicsContext& context, const FloatRect& rect) final
    {
        if (context.paintingDisabled())
            return;
        if (!m_frame)
            updateSoftwareFrame();
        if (!m_frame)
            return;
        FloatSize size { static_cast<float>(CGImageGetWidth(m_frame.get())), static_cast<float>(CGImageGetHeight(m_frame.get())) };
        context.drawNativeImage(m_frame, size, rect, { { }, size });
    }

    void paintCurrentFrameInContext(GraphicsContext& context, const FloatRect& rect) final
    {
        if (context.paintingDisabled())
            return;
        updateSoftwareFrame();
        paint(context, rect);
    }

    static double seconds(QTTime time)
    {
        NSTimeInterval value = 0;
        QTGetTimeInterval(time, &value);
        return value;
    }

    MediaPlayer& m_player;
    RetainPtr<QTMovie> m_movie;
    RetainPtr<QTMovie> m_frameMovie;
#if __MAC_OS_X_VERSION_MIN_REQUIRED >= 1060
    RetainPtr<QTMovieLayer> m_layer;
#endif
    RetainPtr<CGImageRef> m_frame;
    MonotonicTime m_nextFrameTime;
    RefPtr<PlatformMediaResourceLoader> m_loader;
    RefPtr<PlatformMediaResource> m_resource;
    String m_tempPath;
    FileSystem::PlatformFileHandle m_file { FileSystem::invalidPlatformFileHandle };
    Timer m_timer;
    MediaPlayer::NetworkState m_network { MediaPlayer::NetworkState::Empty };
    MediaPlayer::ReadyState m_ready { MediaPlayer::ReadyState::HaveNothing };
    float m_rate { 1 };
    float m_volume { 1 };
    bool m_muted { false };
    bool m_visible { false };
    bool m_wantsPlayback { false };
    bool m_downloadFailed { false };
    bool m_corsPassed { false };
};

class QTKitMediaPlayerFactory final : public MediaPlayerFactory {
public:
    MediaPlayer::MediaEngineIdentifier identifier() const final { return MediaPlayer::MediaEngineIdentifier::WK610QTKit; }
    std::unique_ptr<MediaPlayerPrivateInterface> createMediaEnginePlayer(MediaPlayer* player) const final
    {
        return makeUnique<MediaPlayerPrivateWK610QTKit>(*player);
    }

    void getSupportedTypes(HashSet<String, ASCIICaseInsensitiveHash>& types) const final
    {
        types.add("video/mp4"_s);
        types.add("video/quicktime"_s);
        types.add("audio/mp4"_s);
        types.add("audio/mpeg"_s);
    }

    MediaPlayer::SupportsType supportsTypeAndCodecs(const MediaEngineSupportParameters& parameters) const final
    {
        if (parameters.isMediaSource || parameters.isMediaStream)
            return MediaPlayer::SupportsType::IsNotSupported;
        const auto type = parameters.type.containerType();
        if (type.isEmpty())
            return MediaPlayer::SupportsType::MayBeSupported;
        HashSet<String, ASCIICaseInsensitiveHash> supported;
        getSupportedTypes(supported);
        if (!supported.contains(type))
            return MediaPlayer::SupportsType::IsNotSupported;
        auto codecs = parameters.type.codecs();
        for (const auto& codec : codecs) {
            if (!codec.startsWith("avc1."_s) && !codec.startsWith("mp4a.40."_s) && codec != "mp3"_s)
                return MediaPlayer::SupportsType::IsNotSupported;
        }
        return codecs.isEmpty() ? MediaPlayer::SupportsType::MayBeSupported : MediaPlayer::SupportsType::IsSupported;
    }
};

} // namespace

void registerWK610QTKitMediaEngine(MediaEngineRegistrar registrar)
{
    registrar(makeUnique<QTKitMediaPlayerFactory>());
}

} // namespace WebCore

#endif
