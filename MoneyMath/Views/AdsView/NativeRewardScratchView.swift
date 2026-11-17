//
//  NativeRewardScratchView.swift
//  AdsDemoSwiftUI
//

import SwiftUI
import UIKit
import AdsFramework

struct NativeRewardScratchView: View {
    @StateObject var viewModel: AdsViewModel
    @State private var statusText = "Scratch to reveal your coupon"
    @State private var didRequestNativeReward = false
    @State private var isOfferPresented = false

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    detailsView
                    scratchCard
                    revenueView
                    errorView
                    Spacer(minLength: 40)
                }
                .padding()
            }

            if isOfferPresented, viewModel.mediationNativeRewardAd != nil || !viewModel.carouselNativeRewardAds.isEmpty {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .onTapGesture {
                        isOfferPresented = false
                    }

                VStack(spacing: 0) {
                    if let ad = viewModel.mediationNativeRewardAd {
                        NativeRewardOfferView(ad: ad)
                            .id(ObjectIdentifier(ad))
                            .frame(maxWidth: .infinity)
                            .frame(height: 430)
                    } else {
                        NativeRewardCarouselView(ads: viewModel.carouselNativeRewardAds)
                    }
                }
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(radius: 12)
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
        .onReceive(viewModel.$mediationNativeRewardAd) { ad in
            if ad != nil {
                statusText = "Native reward ad loaded"
                isOfferPresented = true
            }
        }
        .onReceive(viewModel.$carouselNativeRewardAds) { ads in
            if !ads.isEmpty {
                statusText = "Native reward carousel loaded"
                isOfferPresented = true
            }
        }
        .onDisappear {
            isOfferPresented = false
            didRequestNativeReward = false
            viewModel.releaseAds()
        }
    }

    private var detailsView: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("SDK Status")
                .font(.headline)
            Text(viewModel.isAdsterInitialized ? "Adster SDK is initialized" : "Adster SDK not initialized")
                .font(.subheadline)
                .foregroundColor(viewModel.isAdsterInitialized ? .green : .red)
                .padding(8)
                .background(viewModel.isAdsterInitialized ? Color.green.opacity(0.1) : Color.red.opacity(0.1))
                .cornerRadius(6)
            Text("Selected key: \(viewModel.displayKey)")
                .font(.callout)
                .bold()
                .foregroundColor(.brown)
            Text("Placement: \(viewModel.placementKey)")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    private var scratchCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Scratch Card")
                .font(.title3)
                .bold()
            Text(statusText)
                .font(.subheadline)
                .foregroundColor(.secondary)

            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(red: 0.96, green: 0.98, blue: 1.0))
                VStack(spacing: 10) {
                    Text("COUPON UNLOCKED")
                        .font(.headline)
                    Text("ADSTER-DEMO")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.white)
                        .cornerRadius(10)
                }
                ScratchOverlayView(
                    onScratchStarted: {
                        guard !didRequestNativeReward else { return }
                        didRequestNativeReward = true
                        statusText = "Loading native reward ad..."
                        viewModel.loadNativeRewardAd()
                    },
                    onRevealed: {
                        statusText = "Coupon unlocked"
                    }
                )
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            if viewModel.isLoading {
                ProgressView()
                    .progressViewStyle(.circular)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    @ViewBuilder
    private var revenueView: some View {
        if let revenueMessage = viewModel.revenueMessage {
            Text(revenueMessage)
                .font(.footnote)
                .foregroundColor(.purple)
                .padding(8)
                .background(Color.purple.opacity(0.1))
                .cornerRadius(6)
        }
    }

    @ViewBuilder
    private var errorView: some View {
        if let error = viewModel.error {
            Text("Error: \(error)")
                .font(.callout)
                .foregroundColor(.red)
        }
    }
}

private struct ScratchOverlayView: UIViewRepresentable {
    let onScratchStarted: () -> Void
    let onRevealed: () -> Void

    func makeUIView(context: Context) -> ScratchOverlayUIView {
        let view = ScratchOverlayUIView()
        view.onScratchStarted = onScratchStarted
        view.onRevealed = onRevealed
        return view
    }

    func updateUIView(_ uiView: ScratchOverlayUIView, context: Context) {
        uiView.onScratchStarted = onScratchStarted
        uiView.onRevealed = onRevealed
    }
}

private final class ScratchOverlayUIView: UIView {
    var onScratchStarted: (() -> Void)?
    var onRevealed: (() -> Void)?

    private let revealThreshold: CGFloat = 0.55
    private let sampleStep = 8
    private let coverColor = UIColor(red: 0.73, green: 0.75, blue: 0.80, alpha: 1.0)
    private var maskImage: UIImage?
    private var maskContext: CGContext?
    private var didStart = false
    private var didReveal = false
    private var lastPoint = CGPoint.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isOpaque = false
        backgroundColor = .clear
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0, maskImage == nil else { return }
        createMask()
    }

    override func draw(_ rect: CGRect) {
        maskImage?.draw(in: bounds)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !didReveal, let point = touches.first?.location(in: self) else { return }
        if !didStart {
            didStart = true
            onScratchStarted?()
        }
        lastPoint = point
        clearLine(from: point, to: point)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !didReveal, let point = touches.first?.location(in: self) else { return }
        clearLine(from: lastPoint, to: point)
        lastPoint = point
        revealIfNeeded()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !didReveal else { return }
        if let point = touches.first?.location(in: self) {
            clearLine(from: lastPoint, to: point)
        }
        revealIfNeeded()
    }

    private func createMask() {
        let size = bounds.size
        UIGraphicsBeginImageContextWithOptions(size, false, 0)
        coverColor.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        maskImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        setNeedsDisplay()
    }

    private func clearLine(from start: CGPoint, to end: CGPoint) {
        guard let currentImage = maskImage else { return }
        UIGraphicsBeginImageContextWithOptions(bounds.size, false, 0)
        currentImage.draw(in: bounds)
        let path = UIBezierPath()
        path.move(to: start)
        path.addLine(to: end)
        path.lineWidth = 52
        path.lineCapStyle = .round
        UIColor.clear.setStroke()
        path.stroke(with: .clear, alpha: 1)
        maskImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        setNeedsDisplay()
    }

    private func revealIfNeeded() {
        guard scratchPercent() >= revealThreshold else { return }
        didReveal = true
        maskImage = nil
        setNeedsDisplay()
        onRevealed?()
    }

    private func scratchPercent() -> CGFloat {
        guard let cgImage = maskImage?.cgImage,
              let data = cgImage.dataProvider?.data,
              let pointer = CFDataGetBytePtr(data) else {
            return didReveal ? 1 : 0
        }

        let width = cgImage.width
        let height = cgImage.height
        let bytesPerRow = cgImage.bytesPerRow
        var transparent = 0
        var total = 0

        for y in stride(from: 0, to: height, by: sampleStep) {
            for x in stride(from: 0, to: width, by: sampleStep) {
                total += 1
                let offset = y * bytesPerRow + x * 4 + 3
                if pointer[offset] == 0 {
                    transparent += 1
                }
            }
        }

        return total == 0 ? 0 : CGFloat(transparent) / CGFloat(total)
    }
}

struct NativeRewardCarouselView: View {
    let ads: [MediationNativeRewardAd]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if ads.count > 1 {
                Text("Swipe to explore \(ads.count) offers")
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
            }
            GeometryReader { geometry in
                ScrollView(.horizontal, showsIndicators: true) {
                    HStack(spacing: 12) {
                        ForEach(ads, id: \.selfIdentifier) { ad in
                            NativeRewardOfferView(ad: ad)
                                .frame(width: max(1, geometry.size.width - 48), height: 430)
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
            .frame(height: 450)
        }
    }
}

private extension MediationNativeRewardAd {
    var selfIdentifier: ObjectIdentifier { ObjectIdentifier(self) }
}

struct NativeRewardOfferView: UIViewRepresentable {
    let ad: MediationNativeRewardAd

    func makeUIView(context: Context) -> UIView {
        NativeRewardOfferUIKitView(ad: ad)
    }

    func updateUIView(_ uiView: UIView, context: Context) {
    }
}

private final class NativeRewardOfferUIKitView: UIView {
    private let ad: MediationNativeRewardAd

    init(ad: MediationNativeRewardAd) {
        self.ad = ad
        super.init(frame: .zero)
        buildView()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildView() {
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.alwaysBounceVertical = false
        addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        let adView = MediationNativeRewardAdView()
        adView.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(adView)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        adView.addSubview(stack)

        let header = UIStackView()
        header.axis = .horizontal
        header.alignment = .center
        header.spacing = 12

        let logoView = UIImageView()
        logoView.contentMode = .scaleAspectFill
        logoView.clipsToBounds = true
        logoView.backgroundColor = UIColor.systemGray5
        logoView.layer.cornerRadius = 24
        logoView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            logoView.widthAnchor.constraint(equalToConstant: 48),
            logoView.heightAnchor.constraint(equalToConstant: 48)
        ])

        let titleStack = UIStackView()
        titleStack.axis = .vertical
        titleStack.spacing = 3

        let advertiser = UILabel()
        advertiser.text = firstNonEmpty(ad.advertiser, firstNonEmpty(ad.brand, "Featured offer"))
        advertiser.font = .systemFont(ofSize: 13)
        advertiser.textColor = .secondaryLabel

        let title = UILabel()
        title.text = firstNonEmpty(ad.headline, "Native Reward Offer")
        title.font = .boldSystemFont(ofSize: 18)
        title.numberOfLines = 0

        titleStack.addArrangedSubview(advertiser)
        titleStack.addArrangedSubview(title)
        header.addArrangedSubview(logoView)
        header.addArrangedSubview(titleStack)

        let mediaContainer = UIView()
        mediaContainer.backgroundColor = UIColor.systemGray6
        mediaContainer.layer.cornerRadius = 12
        mediaContainer.clipsToBounds = true
        mediaContainer.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            mediaContainer.heightAnchor.constraint(equalToConstant: 150)
        ])

        let body = UILabel()
        body.text = nonEmpty(ad.body)
        body.isHidden = body.text == nil
        body.font = .systemFont(ofSize: 14)
        body.numberOfLines = 0

        let codeContainer = UIView()
        codeContainer.backgroundColor = UIColor.systemGray6
        codeContainer.layer.cornerRadius = 10
        codeContainer.translatesAutoresizingMaskIntoConstraints = false

        let code = UILabel()
        let couponCode = nonEmpty(ad.reward?.coupon?.code)
        code.text = couponCode.map { "Code: \($0)" }
        code.font = .boldSystemFont(ofSize: 16)
        code.textColor = .label
        code.textAlignment = .center
        code.numberOfLines = 0
        code.translatesAutoresizingMaskIntoConstraints = false
        codeContainer.addSubview(code)

        NSLayoutConstraint.activate([
            code.leadingAnchor.constraint(equalTo: codeContainer.leadingAnchor, constant: 12),
            code.trailingAnchor.constraint(equalTo: codeContainer.trailingAnchor, constant: -12),
            code.topAnchor.constraint(equalTo: codeContainer.topAnchor, constant: 10),
            code.bottomAnchor.constraint(equalTo: codeContainer.bottomAnchor, constant: -10)
        ])

        let cta = UIButton(type: .system)
        cta.setTitle(firstNonEmpty(ad.callToAction, "Redeem now"), for: .normal)
        cta.titleLabel?.font = .boldSystemFont(ofSize: 16)
        cta.backgroundColor = .systemBlue
        cta.tintColor = .white
        cta.layer.cornerRadius = 10
        cta.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)

        stack.addArrangedSubview(header)
        if ad.mediaView != nil { stack.addArrangedSubview(mediaContainer) }
        stack.addArrangedSubview(body)
        if couponCode != nil { stack.addArrangedSubview(codeContainer) }
        if let seconds = ad.reward?.coupon?.expiresAt, (0...253402300799).contains(seconds) {
            let expiry = UILabel()
            expiry.font = .preferredFont(forTextStyle: .footnote)
            expiry.textColor = .secondaryLabel
            expiry.numberOfLines = 0
            expiry.text = "Expires " + DateFormatter.localizedString(
                from: Date(timeIntervalSince1970: TimeInterval(seconds)), dateStyle: .medium, timeStyle: .none)
            stack.addArrangedSubview(expiry)
        }
        addRewardDetail("Reward", text: ad.reward?.description, to: stack)
        addRewardDetail("How to redeem", text: ad.reward?.redemptionInstructions, html: true, to: stack)
        addRewardDetail("Terms & conditions", text: ad.reward?.tnc, html: true, to: stack)
        stack.addArrangedSubview(cta)

        NSLayoutConstraint.activate([
            adView.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            adView.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            adView.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            adView.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            adView.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            stack.leadingAnchor.constraint(equalTo: adView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: adView.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: adView.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: adView.bottomAnchor, constant: -16)
        ])

        if let mediaView = ad.mediaView {
            mediaView.removeFromSuperview()
            mediaView.translatesAutoresizingMaskIntoConstraints = false
            mediaContainer.addSubview(mediaView)
            NSLayoutConstraint.activate([
                mediaView.leadingAnchor.constraint(equalTo: mediaContainer.leadingAnchor),
                mediaView.trailingAnchor.constraint(equalTo: mediaContainer.trailingAnchor),
                mediaView.topAnchor.constraint(equalTo: mediaContainer.topAnchor),
                mediaView.bottomAnchor.constraint(equalTo: mediaContainer.bottomAnchor)
            ])
        }

        if let logo = ad.logo ?? ad.icon, let url = URL(string: logo) {
            loadImage(url: url, into: logoView)
        }

        adView.advertiserView = advertiser
        adView.headlineView = title
        adView.bodyView = body
        adView.ctaView = cta
        adView.logoView = logoView
        adView.mediaView = mediaContainer
        adView.setNativeRewardAd(nativeRewardAd: ad)
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return value
    }

    private func firstNonEmpty(_ value: String?, _ fallback: String) -> String {
        nonEmpty(value) ?? fallback
    }

    private func addRewardDetail(_ heading: String, text: String?, html: Bool = false, to stack: UIStackView) {
        guard let text = nonEmpty(text) else { return }
        let title = UILabel()
        title.text = heading
        title.font = .preferredFont(forTextStyle: .headline)
        title.adjustsFontForContentSizeCategory = true
        title.numberOfLines = 0
        stack.addArrangedSubview(title)
        if html {
            // Keep terms links independent of the ad's registered CTA/body click gestures.
            let content = UITextView()
            content.isEditable = false
            content.isSelectable = true
            content.isScrollEnabled = false
            content.backgroundColor = .clear
            content.textContainerInset = .zero
            content.textContainer.lineFragmentPadding = 0
            content.adjustsFontForContentSizeCategory = true
            if let data = text.data(using: .utf8),
               let parsed = try? NSMutableAttributedString(data: data, options: [
                   .documentType: NSAttributedString.DocumentType.html,
                   .characterEncoding: String.Encoding.utf8.rawValue
               ], documentAttributes: nil) {
                let range = NSRange(location: 0, length: parsed.length)
                parsed.addAttributes([.font: UIFont.preferredFont(forTextStyle: .body),
                                      .foregroundColor: UIColor.label], range: range)
                content.attributedText = parsed
            } else {
                content.text = text
                content.font = .preferredFont(forTextStyle: .body)
            }
            content.linkTextAttributes = [.foregroundColor: UIColor.link]
            stack.addArrangedSubview(content)
        } else {
            let content = UILabel()
            content.text = text
            content.font = .preferredFont(forTextStyle: .body)
            content.adjustsFontForContentSizeCategory = true
            content.numberOfLines = 0
            stack.addArrangedSubview(content)
        }
    }

    private func loadImage(url: URL, into imageView: UIImageView) {
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data, let image = UIImage(data: data) else { return }
            DispatchQueue.main.async {
                imageView.image = image
            }
        }.resume()
    }
}
