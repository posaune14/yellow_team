import Page from '../components/Page'

export default function Privacy() {
  return (
    <Page title="Privacy Policy">
      <p>Last updated: December 24, 2026</p>
      <p>
        PantryLink collects as little as it can. You don&apos;t need an account to use the app. We don&apos;t sell your
        information, show ads or track you.
      </p>

      <h2>If you use the iOS app</h2>
      <p>The pantries you save and your alert setting are kept on your phone. If you allow notifications, we also store:</p>
      <ul>
        <li>A notification token from Apple, which lets us send alerts to your phone</li>
        <li>The list of pantries you saved</li>
        <li>
          Your approximate location from the last time you used the app, if you allow location. It is rounded to about
          half a mile before it leaves your phone.
        </li>
      </ul>
      <p>
        We use these only to decide which alerts to send you: posts from pantries you saved, or that are within 10 miles.
        Each update replaces the last one, so we don&apos;t keep a history of where you have been.
      </p>
      <p>
        If you turn off alerts in the app&apos;s settings, we erase your location. If you turn off location access, we
        erase it the next time you open the app. If you delete the app, we delete your record after Apple tells us that
        your phone can no longer be reached.
      </p>
      <p>
        Your phone uses Apple Maps to find pantries and places, under{' '}
        <a href="https://www.apple.com/legal/privacy/">Apple&apos;s privacy policy</a>. The list of other pantries comes
        from Google Sheets.
      </p>

      <h2>If you run a pantry</h2>
      <p>
        We store your username, your password in scrambled (hashed) form, and your pantry&apos;s name, address, email,
        phone number, website and posts. Everything except your username and password is public in the app. We look up
        your address with the US Census Bureau to place your pantry on the map.
      </p>

      <h2>Older versions of the app</h2>
      <p>
        Before version 2.0, people could create accounts and sign up to volunteer. The app no longer collects this. To
        have your old account or volunteer information deleted, email us.
      </p>

      <h2>Changes and contact</h2>
      <p>
        If this policy changes, we&apos;ll update this page. Questions? Email{' '}
        <a href="mailto:montgomery@thecoderschool.com">montgomery@thecoderschool.com</a>.
      </p>
    </Page>
  )
}
