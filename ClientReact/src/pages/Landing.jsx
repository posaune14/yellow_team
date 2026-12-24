import { useEffect } from 'react'
import { Link } from 'react-router-dom'
import {
  Accordion, Anchor, Box, Button, Container, Group, Image, SimpleGrid, Stack, Text, Title,
} from '@mantine/core'
import { IconBrandApple } from '@tabler/icons-react'

import Brand from '../components/Brand'
import heroPhoto from '../assets/web/hero-volunteer.jpg'
import appstore from '../assets/appstore.svg'
import dashboardShot from '../assets/web/dashboard.webp'
import jfcsLogo from '../assets/web/jfcs.png'
import somersetLogo from '../assets/Somerset.png'
import shotHome from '../assets/web/app/home.webp'
import shotStream from '../assets/web/app/stream.webp'
import shotPantry from '../assets/web/app/pantry.webp'
import photoConaway from '../assets/web/cac/rep-conaway.jpg'
import photoGottheimer from '../assets/web/cac/rep-gottheimer.jpg'
import photoWatsonColeman from '../assets/web/cac/rep-watson-coleman.jpg'
import './Landing.css'

const APP_STORE_URL = 'https://apps.apple.com/us/app/pantrylink/id6754800608'

const appScreens = [
  { shot: shotHome, title: 'Find a pantry', text: 'See the food pantries closest to you, or search any city or zip code. Get directions in one tap.' },
  { shot: shotPantry, title: 'Save it', text: 'Tap the heart to save a pantry. There is no account to create.' },
  { shot: shotStream, title: 'Hear the news', text: 'Get an alert when a pantry you saved, or one within 10 miles, posts an update.' },
]

const awardPhotos = [
  { src: photoConaway, caption: 'PantryLink team meeting with Rep. Herb Conaway', alt: 'PantryLink student team with Representative Herb Conaway at the Congressional App Challenge', pos: '50% 35%' },
  { src: photoGottheimer, caption: 'Presenting PantryLink to Rep. Josh Gottheimer', alt: 'PantryLink team presenting their project board to Representative Josh Gottheimer', pos: '50% 45%' },
  { src: photoWatsonColeman, caption: 'Receiving the Congressional App Challenge award from Rep. Bonnie Watson Coleman', alt: 'PantryLink team receiving Congressional App Challenge certificates from Representative Bonnie Watson Coleman', pos: '50% 40%' },
]

// Keep in step with the FAQ data in index.html
const faqs = [
  { q: "Is PantryLink really free?", a: "Yes. PantryLink is free for food pantries and for the families they serve. Students on the Yellow Team at theCoderSchool Montgomery built it as a community project." },
  { q: "Do I need an account to use the app?", a: "No. Download the app and start looking. The pantries you save are kept on your phone." },
  { q: "Which alerts will I get?", a: "You get an alert when a pantry you saved posts an update, or when any PantryLink pantry within 10 miles does. You can turn alerts off in the app." },
  { q: "How does my pantry join?", a: "Create a free account on this site with your pantry's name and address. You can post your first update right away." },
  { q: "Who is already using PantryLink?", a: "Pantries in New Jersey including Jewish Family and Community Services of Mercer County and The Food Bank Network of Somerset County." },
]

function Landing() {
  useEffect(() => {
    document.title = 'PantryLink | Find Food Pantries Near You'
  }, [])

  return (
    <div className="pl-landing">
      <aside className="pl-ribbon" aria-label="Award">
        2025 Congressional App Challenge winner<span className="pl-desk"> for NJ-12, selected by{' '}
        <a href="https://watsoncoleman.house.gov/" target="_blank" rel="noopener noreferrer">
          Rep. Bonnie Watson Coleman
        </a></span>
      </aside>

      <header className="pl-nav">
        <Container size="lg" py="sm">
          <Group justify="space-between" wrap="nowrap">
            <Brand />
            <Group gap="xl" className="pl-nav-links" visibleFrom="sm" component="nav" aria-label="Main">
              <a href="#app">The app</a>
              <a href="#pantries">For pantries</a>
              <a href="#faq">Questions</a>
            </Group>
            <Button component={Link} to="/signin" variant="outline" radius="xl">Pantry sign in</Button>
          </Group>
        </Container>
      </header>

      <main>
        {/* Hero */}
        <Box component="section" aria-labelledby="hero-title" py={{ base: 28, md: 88 }}>
          <Container size="lg">
            <SimpleGrid cols={{ base: 1, md: 2 }} spacing={{ base: 40, md: 64 }} style={{ alignItems: 'center' }}>
              <Stack gap="lg">
                <Title id="hero-title" order={1} fz={{ base: 36, sm: 48, md: 56 }} lh={1.08}>
                  Find a food pantry near you, and know when it has news.
                </Title>
                <Text fz={{ base: 'md', md: 'lg' }} c="var(--pl-muted)" lh={1.6} maw={480}>
                  PantryLink is a free iPhone app that shows local food pantries and alerts you when they post an update.
                </Text>
                <Group gap="sm">
                  <Button size="md" radius="xl" leftSection={<IconBrandApple size={18} />}
                    component="a" href={APP_STORE_URL} target="_blank" rel="noopener noreferrer">
                    Get the app
                  </Button>
                  <Button size="md" radius="xl" variant="outline" component={Link} to="/signup">
                    Add your pantry
                  </Button>
                </Group>
              </Stack>
              <div className="pl-hero-photo">
                <Image
                  src={heroPhoto}
                  alt="Food pantry volunteer holding a basket of fresh tomatoes next to shelves of canned goods"
                  w="100%"
                  fetchPriority="high"
                />
              </div>
            </SimpleGrid>
          </Container>
        </Box>

        {/* The app */}
        <Box component="section" id="app" aria-labelledby="app-title" className="pl-section-sand" py={{ base: 40, md: 96 }}>
          <Container size="lg">
            <Title id="app-title" order={2} fz={{ base: 28, md: 40 }}>For anyone looking for food</Title>
            <div className="pl-phones">
              {appScreens.map(({ shot, title, text }) => (
                <figure key={title}>
                  <img src={shot} width="620" height="1348" alt={`PantryLink app: ${title.toLowerCase()}`} loading="lazy" />
                  <figcaption>
                    <Title order={3} fz={22}>{title}</Title>
                    <Text c="var(--pl-muted)" lh={1.6} mt={4}>{text}</Text>
                  </figcaption>
                </figure>
              ))}
            </div>
            <a className="pl-appstore" href={APP_STORE_URL} target="_blank" rel="noopener noreferrer">
              <img src={appstore} alt="Download on the App Store" />
            </a>
          </Container>
        </Box>

        {/* For pantries */}
        <Box component="section" id="pantries" aria-labelledby="pantries-title" className="pl-section-dark" py={{ base: 40, md: 104 }}>
          <Container size="lg">
            <SimpleGrid cols={{ base: 1, md: 2 }} spacing={{ base: 32, md: 64 }} style={{ alignItems: 'center' }}>
              <Stack gap="lg" align="flex-start">
                <Title id="pantries-title" order={2} fz={{ base: 28, md: 40 }}>For pantries: one page, one box to type in</Title>
                <Text c="#d6c3ae" lh={1.7}>
                  Write what&apos;s new, such as fresh produce, new hours or a holiday closing, and press Post. It goes to
                  people who saved your pantry and to app users within 10 miles.
                </Text>
                <Button component={Link} to="/signup" size="md" radius="xl" color="brown.2" c="var(--pl-espresso)">
                  Add your pantry for free
                </Button>
              </Stack>
              <Image src={dashboardShot} radius="lg" loading="lazy" alt="The PantryLink page where a pantry writes a post and sees its earlier posts" />
            </SimpleGrid>
          </Container>
        </Box>

        {/* Partners */}
        <Box component="section" id="partners" aria-labelledby="partners-title" py={{ base: 36, md: 96 }}>
          <Container size="lg">
              <Title id="partners-title" order={2} fz={{ base: 28, md: 38 }} ta="center">
                Food banks and pantries using PantryLink
              </Title>
            <SimpleGrid cols={{ base: 2, sm: 3 }} spacing={{ base: 'sm', md: 'lg' }} mt={{ base: 20, md: 40 }}>
              <a className="pl-partner" href="https://www.jfcsonline.org/" target="_blank" rel="noopener noreferrer">
                <Image src={jfcsLogo} alt="Jewish Family and Community Services of Mercer County logo" h={64} w="auto" fit="contain" loading="lazy" />
                <Text fz="sm" c="var(--pl-muted)">Jewish Family and Community Services, Mercer County</Text>
              </a>
              <a className="pl-partner" href="https://www.somersetfoodbank.org/" target="_blank" rel="noopener noreferrer">
                <Image src={somersetLogo} alt="The Food Bank Network of Somerset County logo" h={64} w="auto" fit="contain" loading="lazy" />
                <Text fz="sm" c="var(--pl-muted)">The Food Bank Network of Somerset County</Text>
              </a>
              <Link className="pl-partner pl-partner-invite pl-span-mobile" to="/signup">
                <Text ff="var(--pl-serif)" fz="xl" fw={600} c="var(--pl-espresso)">Your pantry here</Text>
                <Text fz="sm" c="var(--pl-muted)">Get your food bank on PantryLink today →</Text>
              </Link>
            </SimpleGrid>
          </Container>
        </Box>

        {/* FAQ */}
        <Box component="section" id="faq" aria-labelledby="faq-title" className="pl-section-sand" py={{ base: 36, md: 96 }}>
          <Container size="sm">
            <Title id="faq-title" order={2} fz={{ base: 28, md: 38 }} ta="center" mb={{ base: 16, md: 32 }}>
              Questions, answered
            </Title>
            <Accordion variant="separated" radius="md"
              styles={{
                item: { background: '#fffaf3', borderColor: 'var(--pl-oat)' },
                label: { fontWeight: 700, color: 'var(--pl-espresso)' },
                content: { color: 'var(--pl-muted)', lineHeight: 1.7 },
              }}>
              {faqs.map((f) => (
                <Accordion.Item key={f.q} value={f.q}>
                  <Accordion.Control><h3 style={{ all: 'inherit' }}>{f.q}</h3></Accordion.Control>
                  <Accordion.Panel>{f.a}</Accordion.Panel>
                </Accordion.Item>
              ))}
            </Accordion>
          </Container>
        </Box>

        {/* Congressional App Challenge (desktop only) */}
        <Box component="section" id="award" aria-labelledby="award-title" py={96} visibleFrom="sm">
          <Container size="lg">
            <Stack gap={8} maw={640}>
              <Title id="award-title" order={2} fz={38}>From a student project to Capitol Hill</Title>
              <Text c="var(--pl-muted)" lh={1.7}>
                PantryLink was selected by Rep. Bonnie Watson Coleman as the Congressional App Challenge
                winner for New Jersey's 12th District.
              </Text>
            </Stack>
            <SimpleGrid cols={3} spacing="lg" mt={40}>
              {awardPhotos.map((p) => (
                  <figure key={p.caption} className="pl-award-photo">
                    <img src={p.src} alt={p.alt} loading="lazy" style={{ objectPosition: p.pos }} />
                    <figcaption>{p.caption}</figcaption>
                  </figure>
              ))}
            </SimpleGrid>
          </Container>
        </Box>

      </main>

      <footer className="pl-footer">
        <Container size="lg" py={40}>
          <Group justify="space-between" align="flex-start" gap="lg">
            <Stack gap={6}>
              <Text ff="var(--pl-serif)" fz="lg" fw={600} c="#fbf1e4">PantryLink</Text>
              <Text fz="sm">Made with care by the Yellow Team. <Anchor component={Link} to="/credits" c="#f1e4d3" fz="sm">Meet the team</Anchor></Text>
            </Stack>
            <Group gap="lg" fz="sm">
              <Anchor component={Link} to="/privacy" c="#f1e4d3" fz="sm">Privacy Policy</Anchor>
              <Anchor href="https://congressionalappchallenge.us/" target="_blank" rel="noopener noreferrer" c="#f1e4d3" fz="sm">Congressional App Challenge</Anchor>
            </Group>
          </Group>
          <Text fz="xs" mt="xl" c="#a8927d">
            © {new Date().getFullYear()}{' '}
            <Anchor href="https://thecoderschool.com/montgomery" target="_blank" rel="noopener noreferrer" c="#cdb8a2" fz="xs">theCoderSchool Montgomery</Anchor>. All rights reserved.
          </Text>
        </Container>
      </footer>
    </div>
  )
}

export default Landing
