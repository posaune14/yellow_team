import { useEffect } from 'react'
import { Container, Title } from '@mantine/core'
import Brand from './Brand'

/** A simple page of text with the logo on top. */
export default function Page({ title, children }) {
  useEffect(() => {
    document.title = `${title} | PantryLink`
  }, [title])

  return (
    <>
      <header className="pl-topbar">
        <Container size="sm" py="sm"><Brand /></Container>
      </header>
      <Container component="main" size="sm" py={{ base: 'lg', sm: 48 }} className="pl-prose">
        <Title order={1} fz={{ base: 30, sm: 40 }}>{title}</Title>
        {children}
      </Container>
    </>
  )
}
