//
//  OnboardingView.swift
//  golf-sync-swing
//
//  Skip or finish into Compare. Camera permission belongs to the Camera tab.
//

import SwiftUI

struct OnboardingView: View {

    let onComplete: (_ chooseVideo: Bool) -> Void

    @State private var currentPage = 0
    @State private var contentBlur: CGFloat = 0

    private let pages = OnboardingFeature.pages

    var body: some View {
        ZStack {
            Color.onboardingDark.ignoresSafeArea()
            pageContent
            chrome
        }
        .onAppear { Analytics.shared.track(.onboardingStarted) }
    }

    // MARK: - Pages

    /// The cross-fading layer. Blurring on the way out and back in is what
    /// makes one page dissolve into the next instead of sliding.
    private var pageContent: some View {
        OnboardingPageView(
            feature: pages[currentPage],
            pageCount: pages.count,
            currentPage: currentPage
        )
        .id(currentPage)
        .transition(.opacity)
        .blur(radius: contentBlur)
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .gesture(swipe)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: Metrics.swipeMinimum)
            .onEnded { drag in
                guard abs(drag.translation.width) > Metrics.swipeThreshold else { return }
                go(to: currentPage + (drag.translation.width < 0 ? 1 : -1))
            }
    }

    // MARK: - Chrome

    /// Top bar and CTA sit above the blurred layer, so they stay sharp while
    /// the page behind them dissolves.
    private var chrome: some View {
        VStack(spacing: 0) {
            OnboardingTopBar(
                canGoBack: currentPage > 0,
                onBack: { go(to: currentPage - 1) },
                onSkip: { finishOnboarding(chooseVideo: false) }
            )
            Spacer()
            OnboardingPrimaryButton(title: pages[currentPage].ctaTitle, action: advancePage)
                .padding(.horizontal, Metrics.ctaHorizontalPadding)
                .padding(.bottom, Metrics.ctaBottomPadding)
        }
    }

    // MARK: - Navigation

    private var isLastPage: Bool {
        currentPage == pages.count - 1
    }

    private func advancePage() {
        // The extra feature pages are still available by swiping.
        if currentPage == 0 || isLastPage {
            finishOnboarding(chooseVideo: currentPage == 0)
        } else {
            go(to: currentPage + 1)
        }
    }

    /// Blur out, swap the page underneath the blur, then sharpen back up.
    private func go(to page: Int) {
        guard pages.indices.contains(page), page != currentPage else { return }
        withAnimation(.easeIn(duration: Metrics.blurOut)) { contentBlur = Metrics.blurRadius }
        withAnimation(.easeInOut(duration: Metrics.crossFade)) { currentPage = page }
        withAnimation(.easeOut(duration: Metrics.blurIn).delay(Metrics.blurOut)) { contentBlur = 0 }
    }

    private func finishOnboarding(chooseVideo: Bool) {
        OnboardingService.shared.completeOnboarding()
        Analytics.shared.track(.onboardingCompleted)
        onComplete(chooseVideo)
    }

    // MARK: - Metrics

    private enum Metrics {
        static let blurRadius: CGFloat = 18
        static let blurOut: TimeInterval = 0.16
        static let blurIn: TimeInterval = 0.30
        static let crossFade: TimeInterval = 0.34
        static let swipeMinimum: CGFloat = 24
        static let swipeThreshold: CGFloat = 60
        static let ctaHorizontalPadding: CGFloat = 28
        static let ctaBottomPadding: CGFloat = 34
    }
}
