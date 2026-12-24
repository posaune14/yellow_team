import { useCallback, useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  ActionIcon, Alert, Anchor, Box, Button, Center, Container, Group, Loader, Menu, Modal,
  PasswordInput, Text, Textarea, Title,
} from '@mantine/core'
import { notifications } from '@mantine/notifications'
import { IconBuildingStore, IconChevronDown, IconLock, IconLogout, IconTrash } from '@tabler/icons-react'
import { api, session } from '../api'
import AsyncForm from '../components/AsyncForm'
import Brand from '../components/Brand'
import PantryFields from '../components/PantryFields'

const MAX_POST_LENGTH = 1000

function postTime(post) {
  if (!post.created_at) return post.date
  return new Date(post.created_at).toLocaleString(undefined, { dateStyle: 'medium', timeStyle: 'short' })
}

export default function Dashboard() {
  const navigate = useNavigate()
  const [pantry, setPantry] = useState(null)
  const [loadError, setLoadError] = useState('')
  const [message, setMessage] = useState('')
  const [posting, setPosting] = useState(false)
  const [dialog, setDialog] = useState(null) // 'details', 'password', or a post to delete

  const signOut = useCallback(() => {
    session.end()
    navigate('/signin', { replace: true })
  }, [navigate])

  /** Like api(), but an expired login goes back to the sign-in page. */
  const call = useCallback(async (...args) => {
    try {
      return await api(...args)
    } catch (error) {
      if (error.signedOut) signOut()
      throw error
    }
  }, [signOut])

  const load = useCallback(async () => {
    setLoadError('')
    try {
      setPantry(await call('GET', '/pantry/me'))
    } catch (error) {
      setLoadError(error.message)
    }
  }, [call])

  useEffect(() => {
    document.title = 'Your stream | PantryLink'
    if (session.exists()) load()
    else signOut()
  }, [load, signOut])

  const publish = async (event) => {
    event.preventDefault()
    setPosting(true)
    try {
      const post = await call('POST', '/pantry/me/stream', { message })
      setPantry((p) => ({ ...p, stream: [post, ...p.stream] }))
      setMessage('')
      notifications.show({ message: 'Posted to your stream', color: 'green' })
    } catch (error) {
      notifications.show({ message: error.message, color: 'red' })
    } finally {
      setPosting(false)
    }
  }

  const deletePost = async () => {
    await call('DELETE', `/pantry/me/stream/${dialog.id}`)
    setPantry((p) => ({ ...p, stream: p.stream.filter((post) => post.id !== dialog.id) }))
    setDialog(null)
  }

  const saveDetails = async (values) => {
    setPantry(await call('PUT', '/pantry/me', values))
    setDialog(null)
    notifications.show({ message: 'Details saved', color: 'green' })
  }

  const changePassword = async (values) => {
    await call('PUT', '/pantry/me/password', values)
    setDialog(null)
    notifications.show({ message: 'Password changed', color: 'green' })
  }

  if (!pantry) {
    return (
      <Center mih="100vh" p="md">
        {loadError
          ? <Alert color="red" title={loadError}><Button onClick={load} mt="xs">Try again</Button></Alert>
          : <Loader aria-label="Loading your stream" />}
      </Center>
    )
  }

  const closeDialog = () => setDialog(null)

  return (
    <>
      <header className="pl-topbar">
        <Container size="sm" py="sm">
          <Group justify="space-between" wrap="nowrap">
            <Brand />
            <Menu position="bottom-end" width={200}>
              <Menu.Target>
                <Button variant="subtle" rightSection={<IconChevronDown size={16} />}>Account</Button>
              </Menu.Target>
              <Menu.Dropdown>
                <Menu.Item leftSection={<IconBuildingStore size={16} />} onClick={() => setDialog('details')}>Pantry details</Menu.Item>
                <Menu.Item leftSection={<IconLock size={16} />} onClick={() => setDialog('password')}>Change password</Menu.Item>
                <Menu.Item leftSection={<IconLogout size={16} />} onClick={signOut}>Sign out</Menu.Item>
              </Menu.Dropdown>
            </Menu>
          </Group>
        </Container>
      </header>

      <Container component="main" size="sm" py={{ base: 'lg', sm: 40 }}>
        <Title order={1} fz={{ base: 26, sm: 34 }} mb="lg">{pantry.name}</Title>

        {!pantry.on_map && (
          <Alert color="orange" mb="lg" title="We can't find your address on the map">
            Until it's fixed, only people who saved your pantry get alerts, not everyone nearby.{' '}
            <Anchor component="button" type="button" fw={700} fz="sm" onClick={() => setDialog('details')}>
              Check your address
            </Anchor>
          </Alert>
        )}

        <form onSubmit={publish}>
          <Textarea
            label="New post"
            description="Goes to people who saved your pantry or are within 10 miles."
            placeholder="Fresh produce today until 5 pm"
            size="md"
            autosize
            minRows={3}
            maxLength={MAX_POST_LENGTH}
            value={message}
            onChange={(event) => setMessage(event.target.value)}
          />
          <Group justify="space-between" mt="sm">
            <Text fz="sm" c="dimmed">{message.length} / {MAX_POST_LENGTH}</Text>
            <Button type="submit" size="md" loading={posting} disabled={!message.trim()}>Post</Button>
          </Group>
        </form>

        <Title order={2} fz={22} mt={40} mb="sm">Your posts</Title>
        {pantry.stream.length === 0
          ? <Text c="dimmed">Nothing yet. Your first post will show up here.</Text>
          : (
            <ul className="pl-posts">
              {pantry.stream.map((post) => (
                <li key={post.id}>
                  <Group justify="space-between" align="flex-start" wrap="nowrap">
                    <Box>
                      <Text className="pl-post-text">{post.message}</Text>
                      <Text fz="sm" c="dimmed" mt={4}>{postTime(post)}</Text>
                    </Box>
                    <ActionIcon variant="subtle" color="red" size="lg" aria-label="Delete post" onClick={() => setDialog(post)}>
                      <IconTrash size={18} />
                    </ActionIcon>
                  </Group>
                </li>
              ))}
            </ul>
          )}
      </Container>

      <Modal opened={dialog === 'details'} onClose={closeDialog} title="Pantry details" centered>
        <AsyncForm submitLabel="Save" onSubmit={saveDetails}><PantryFields pantry={pantry} /></AsyncForm>
      </Modal>

      <Modal opened={dialog === 'password'} onClose={closeDialog} title="Change password" centered>
        <AsyncForm submitLabel="Change password" onSubmit={changePassword}>
          <PasswordInput name="current_password" label="Current password" autoComplete="current-password" required />
          <PasswordInput name="new_password" label="New password" description="At least 8 characters" minLength={8} autoComplete="new-password" required />
        </AsyncForm>
      </Modal>

      <Modal opened={Boolean(dialog?.id)} onClose={closeDialog} title="Delete this post?" centered>
        <AsyncForm submitLabel="Delete post" onSubmit={deletePost}>
          <Text>It disappears from the app. Alerts that already went out can't be taken back.</Text>
        </AsyncForm>
      </Modal>
    </>
  )
}
