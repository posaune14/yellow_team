import Page from '../components/Page'

const team = [
  { name: 'Joshua Sambol', work: 'Mostly frontend: app and website' },
  { name: 'Nipur Bhavsar', work: 'Full stack: app and database' },
  { name: 'Michael Youtz', work: 'Mostly backend: app and server' },
  { name: 'Naisha Singh', work: 'Full stack: app and database' },
]

export default function Credits() {
  return (
    <Page title="Meet the Yellow Team">
      <p>
        We built PantryLink as students at theCoderSchool Montgomery. It won the 2025{' '}
        <a href="https://congressionalappchallenge.us/">Congressional App Challenge</a> for New Jersey&apos;s 12th District.
      </p>
      <ul>
        {team.map(({ name, work }) => <li key={name}><strong>{name}</strong>. {work}</li>)}
      </ul>
      <h2>Special thanks</h2>
      <p><strong>Sina Hernandez</strong>, our amazing teacher, who played a big role in the development of this project.</p>
      <h2>Built with</h2>
      <p>SwiftUI, React, Mantine, Flask, Python and MongoDB.</p>
    </Page>
  )
}
